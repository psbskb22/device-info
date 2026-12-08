#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"
#include "usage_reader.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  FlMethodChannel* battery_channel;
  FlMethodChannel* connection_channel;
  FlMethodChannel* usage_channel;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Reads a sysfs attribute as a trimmed string, or nullptr if it is missing.
static gchar* read_attribute(const gchar* dir, const gchar* name) {
  g_autofree gchar* path = g_build_filename(dir, name, nullptr);
  gchar* contents = nullptr;
  if (!g_file_get_contents(path, &contents, nullptr, nullptr)) {
    return nullptr;
  }
  return g_strstrip(contents);
}

// The first battery under /sys/class/power_supply, as the map
// lib/app/modules/home/stores/battery_reader_native.dart expects, or a null
// value on machines without a battery.
static FlValue* read_battery_info() {
  const gchar* root = "/sys/class/power_supply";
  g_autoptr(GDir) dir = g_dir_open(root, 0, nullptr);
  if (dir == nullptr) {
    return fl_value_new_null();
  }

  const gchar* entry;
  while ((entry = g_dir_read_name(dir)) != nullptr) {
    g_autofree gchar* supply = g_build_filename(root, entry, nullptr);
    g_autofree gchar* type = read_attribute(supply, "type");
    g_autofree gchar* capacity = read_attribute(supply, "capacity");
    if (g_strcmp0(type, "Battery") != 0 || capacity == nullptr) {
      continue;
    }

    FlValue* info = fl_value_new_map();
    fl_value_set_string_take(
        info, "level", fl_value_new_int(g_ascii_strtoll(capacity, nullptr, 10)));

    // Left out for "Full", "Not charging" and "Unknown".
    g_autofree gchar* status = read_attribute(supply, "status");
    if (g_strcmp0(status, "Charging") == 0 ||
        g_strcmp0(status, "Discharging") == 0) {
      fl_value_set_string_take(
          info, "isCharging",
          fl_value_new_bool(g_strcmp0(status, "Charging") == 0));
    }

    // Not every driver reports these. Health is an id such as "good".
    g_autofree gchar* health = read_attribute(supply, "health");
    if (health != nullptr) {
      g_autofree gchar* id = g_ascii_strdown(health, -1);
      g_strdelimit(id, " ", '_');
      fl_value_set_string_take(info, "health", fl_value_new_string(id));
    }

    // voltage_now is in µV; charge_now, the charge left, in µAh.
    g_autofree gchar* voltage = read_attribute(supply, "voltage_now");
    if (voltage != nullptr) {
      fl_value_set_string_take(
          info, "voltageMv",
          fl_value_new_int(g_ascii_strtoll(voltage, nullptr, 10) / 1000));
    }
    g_autofree gchar* charge = read_attribute(supply, "charge_now");
    if (charge != nullptr) {
      fl_value_set_string_take(
          info, "chargeCounterUah",
          fl_value_new_int(g_ascii_strtoll(charge, nullptr, 10)));
    }
    return info;
  }
  return fl_value_new_null();
}

// Answers getBatteryInfo on the app's battery channel.
static void battery_method_call_cb(FlMethodChannel* channel,
                                   FlMethodCall* method_call,
                                   gpointer user_data) {
  g_autoptr(FlMethodResponse) response = nullptr;
  if (g_strcmp0(fl_method_call_get_name(method_call), "getBatteryInfo") == 0) {
    g_autoptr(FlValue) info = read_battery_info();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(info));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  g_autoptr(GError) error = nullptr;
  if (!fl_method_call_respond(method_call, response, &error)) {
    g_warning("Failed to send the battery info: %s", error->message);
  }
}

// The interface of the first default route in a /proc/net route table, or
// nullptr. |iface_column| and |is_default| fit the IPv4 or IPv6 table.
static gchar* default_route_interface(const gchar* table, guint iface_column,
                                      gboolean (*is_default)(gchar**)) {
  g_autofree gchar* contents = nullptr;
  if (!g_file_get_contents(table, &contents, nullptr, nullptr)) {
    return nullptr;
  }
  g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
  for (gchar** line = lines; *line != nullptr; line++) {
    g_auto(GStrv) fields = g_strsplit_set(g_strstrip(*line), " \t", -1);
    // Drop the empty fields that runs of spaces leave.
    g_autoptr(GPtrArray) columns = g_ptr_array_new();
    for (gchar** field = fields; *field != nullptr; field++) {
      if (**field != '\0') g_ptr_array_add(columns, *field);
    }
    g_ptr_array_add(columns, nullptr);
    gchar** row = reinterpret_cast<gchar**>(columns->pdata);
    if (columns->len > iface_column + 1 && is_default(row)) {
      return g_strdup(row[iface_column]);
    }
  }
  return nullptr;
}

// /proc/net/route: Iface Destination Gateway ...; the default route goes to
// 00000000.
static gboolean is_ipv4_default(gchar** row) {
  return g_strcmp0(row[1], "00000000") == 0;
}

// /proc/net/ipv6_route: destination, prefix length, ..., then the interface
// last; the default route is ::/0.
static gboolean is_ipv6_default(gchar** row) {
  return g_strcmp0(row[0], "00000000000000000000000000000000") == 0 &&
         g_strcmp0(row[1], "00") == 0 && g_strcmp0(row[9], "lo") != 0;
}

// The kinds of network the default route goes through, such as ["wifi"], as
// lib/app/modules/home/stores/connection.dart names them. Empty when there
// is no default route.
static FlValue* read_connection() {
  FlValue* types = fl_value_new_list();
  g_autofree gchar* iface =
      default_route_interface("/proc/net/route", 0, is_ipv4_default);
  if (iface == nullptr) {
    iface = default_route_interface("/proc/net/ipv6_route", 9,
                                    is_ipv6_default);
  }
  if (iface == nullptr) return types;

  g_autofree gchar* dir = g_build_filename("/sys/class/net", iface, nullptr);
  g_autofree gchar* wireless = g_build_filename(dir, "wireless", nullptr);
  g_autofree gchar* type = read_attribute(dir, "type");
  const gchar* name;
  if (g_file_test(wireless, G_FILE_TEST_EXISTS)) {
    name = "wifi";
  } else if (g_str_has_prefix(iface, "ww")) {
    name = "mobile";  // wwan0 and the like.
  } else if (g_str_has_prefix(iface, "tun") ||
             g_str_has_prefix(iface, "wg") ||
             g_str_has_prefix(iface, "ppp") ||
             g_strcmp0(type, "65534") == 0) {
    name = "vpn";  // Tunnels have no link-layer type (ARPHRD_NONE).
  } else if (g_strcmp0(type, "1") == 0) {
    name = "ethernet";  // ARPHRD_ETHER.
  } else {
    name = "other";
  }
  fl_value_append_take(types, fl_value_new_string(name));
  return types;
}

// Answers getConnection on the app's connection channel.
static void connection_method_call_cb(FlMethodChannel* channel,
                                      FlMethodCall* method_call,
                                      gpointer user_data) {
  g_autoptr(FlMethodResponse) response = nullptr;
  if (g_strcmp0(fl_method_call_get_name(method_call), "getConnection") == 0) {
    g_autoptr(FlValue) types = read_connection();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(types));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  g_autoptr(GError) error = nullptr;
  if (!fl_method_call_respond(method_call, response, &error)) {
    g_warning("Failed to send the connection: %s", error->message);
  }
}

// Reads the usage on a worker thread; the task's result is the FlValue.
static void usage_task_thread_cb(GTask* task, gpointer source_object,
                                 gpointer task_data,
                                 GCancellable* cancellable) {
  g_task_return_pointer(task, read_usage(),
                        reinterpret_cast<GDestroyNotify>(fl_value_unref));
}

// Back on the main thread: answers the getUsage call the task carries.
static void usage_task_done_cb(GObject* source_object, GAsyncResult* result,
                               gpointer user_data) {
  FlMethodCall* method_call = FL_METHOD_CALL(g_task_get_task_data(G_TASK(result)));
  g_autoptr(FlValue) usage =
      static_cast<FlValue*>(g_task_propagate_pointer(G_TASK(result), nullptr));
  g_autoptr(FlMethodResponse) response =
      FL_METHOD_RESPONSE(fl_method_success_response_new(usage));

  g_autoptr(GError) error = nullptr;
  if (!fl_method_call_respond(method_call, response, &error)) {
    g_warning("Failed to send the usage: %s", error->message);
  }
}

// Answers getUsage on the app's usage channel. Reading means a file or more
// per process, so it happens off the main thread.
static void usage_method_call_cb(FlMethodChannel* channel,
                                 FlMethodCall* method_call,
                                 gpointer user_data) {
  if (g_strcmp0(fl_method_call_get_name(method_call), "getUsage") != 0) {
    g_autoptr(FlMethodResponse) response =
        FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
    fl_method_call_respond(method_call, response, nullptr);
    return;
  }
  g_autoptr(GTask) task = g_task_new(nullptr, nullptr, usage_task_done_cb, nullptr);
  g_task_set_task_data(task, g_object_ref(method_call), g_object_unref);
  g_task_run_in_thread(task, usage_task_thread_cb);
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  gtk_window_set_default_size(window, 1280, 720);

  // If you want to use a header bar, uncomment the following lines.
  // Header bars are commonly used in GNOME based desktop environments and
  // allow additional widgets to be added to the title bar.
  // See https://docs.gtk.org/gtk3/class.HeaderBar.html
  // GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
  // gtk_widget_show(GTK_WIDGET(header_bar));
  // gtk_header_bar_set_show_close_button(header_bar, TRUE);
  // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));

  gtk_window_set_title(window, "Device Info");

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->battery_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "com.psbskb.deviceinfo/battery", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->battery_channel, battery_method_call_cb, self, nullptr);

  self->connection_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "com.psbskb.deviceinfo/connection", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->connection_channel, connection_method_call_cb, self, nullptr);

  self->usage_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "com.psbskb.deviceinfo/usage", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->usage_channel, usage_method_call_cb, self, nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->battery_channel);
  g_clear_object(&self->connection_channel);
  g_clear_object(&self->usage_channel);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
