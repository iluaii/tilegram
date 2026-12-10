cmake_minimum_required(VERSION 3.21)
project(tilegram_customization LANGUAGES CXX)

find_package(Qt6 REQUIRED COMPONENTS QuickWidgets Network Test)
find_package(tomlplusplus CONFIG QUIET)
if (NOT TARGET tomlplusplus::tomlplusplus)
    find_path(TILEGRAM_TOMLPLUSPLUS_INCLUDE_DIR toml++/toml.hpp REQUIRED)
endif()

set(CMAKE_AUTOMOC ON)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(native "${CMAKE_CURRENT_SOURCE_DIR}/../tdesktop/void-build/Telegram/SourceFiles")

add_library(tilegram_shell STATIC
    "${native}/tilegram/config.cpp"
    "${native}/tilegram/control.cpp"
    "${native}/tilegram/control.h"
    "${native}/tilegram/shell.cpp"
    "${native}/tilegram/system_stats.cpp"
    "${native}/tilegram/system_stats.h"
    "${native}/tilegram/recolor.cpp"
    "${native}/tilegram/recolor.h"
    "${native}/tilegram/widget_types.cpp"
    "${native}/tilegram/widget_types.h"
    "${native}/tilegram/shell.h"
    "${native}/tilegram/theme_transition.cpp"
    "${native}/tilegram/theme_transition.h"
    "${native}/tilegram/workspace.cpp"
    "${native}/tilegram/workspace.h")
target_include_directories(tilegram_shell PUBLIC "${native}")
target_link_libraries(tilegram_shell PUBLIC Qt6::QuickWidgets Qt6::Network)
if (WIN32)
    target_link_libraries(tilegram_shell PRIVATE iphlpapi)
elseif (CMAKE_SYSTEM_NAME STREQUAL "Linux")
    find_package(Qt6 REQUIRED COMPONENTS DBus)
    target_link_libraries(tilegram_shell PUBLIC Qt6::DBus)
endif()
if (TARGET tomlplusplus::tomlplusplus)
    target_link_libraries(tilegram_shell PRIVATE tomlplusplus::tomlplusplus)
else()
    target_include_directories(tilegram_shell PRIVATE "${TILEGRAM_TOMLPLUSPLUS_INCLUDE_DIR}")
endif()

add_executable(tilegram-preview preview.cpp)
target_compile_definitions(tilegram-preview PRIVATE
    TILEGRAM_PALETTE_FILE="${native}/../lib_ui/ui/colors.palette")

# Socket client without dependencies: POSIX only.
add_executable(tilegramctl "${native}/tilegram/tilegramctl.cpp")
target_link_libraries(tilegram-preview PRIVATE tilegram_shell)

enable_testing()
foreach (name config_test shell_test)
    add_executable(${name} tests/${name}.cpp)
    target_link_libraries(${name} PRIVATE tilegram_shell Qt6::Test)
    add_test(NAME ${name} COMMAND ${name})
    set_tests_properties(${name} PROPERTIES
        WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software")
endforeach()
