#ifndef RUNNER_CONNECTION_READER_H_
#define RUNNER_CONNECTION_READER_H_

#include <string>
#include <vector>

// The kinds of network Windows routes internet traffic through, such as
// {"wifi"}, as lib/app/modules/home/stores/connection.dart names them.
// Empty when there is no route to the internet.
std::vector<std::string> ReadConnection();

#endif  // RUNNER_CONNECTION_READER_H_
