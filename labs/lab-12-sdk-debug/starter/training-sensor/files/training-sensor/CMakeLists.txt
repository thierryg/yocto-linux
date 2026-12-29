# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.20)
project(training-sensor VERSION 1.0 LANGUAGES C)

# Both searches must end in the target sysroot, never on the host.
find_path(GREETING_INCLUDE_DIR greeting.h REQUIRED)
find_library(GREETING_LIBRARY greeting REQUIRED)

add_executable(training-sensor main.c stats.c)
target_include_directories(training-sensor PRIVATE ${GREETING_INCLUDE_DIR})
target_link_libraries(training-sensor PRIVATE ${GREETING_LIBRARY})

include(GNUInstallDirs)
install(TARGETS training-sensor RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
