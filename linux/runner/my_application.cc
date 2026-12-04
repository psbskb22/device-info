#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  FlMethodChannel* battery_channel;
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
