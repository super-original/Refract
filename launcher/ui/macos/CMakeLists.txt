# The SwiftUI half of the native macOS chrome. It lives in its own directory to stay clear of the C++ flags of the launcher targets.
enable_language(Swift)

set_directory_properties(PROPERTIES COMPILE_DEFINITIONS "" COMPILE_OPTIONS "")
set(CMAKE_AUTOMOC OFF)
set(CMAKE_AUTOUIC OFF)
set(CMAKE_AUTORCC OFF)

add_library(GlassShell STATIC GlassShell.swift)
target_compile_options(GlassShell PRIVATE
    "SHELL:-import-objc-header \"${CMAKE_CURRENT_SOURCE_DIR}/GlassBridge.h\""
    "SHELL:-swift-version 5"
    -parse-as-library
)
if(CMAKE_OSX_DEPLOYMENT_TARGET AND NOT CMAKE_OSX_ARCHITECTURES MATCHES ";")
    # The Ninja generators don't pass this on to the Swift compiler
    target_compile_options(GlassShell PRIVATE "SHELL:-target ${CMAKE_SYSTEM_PROCESSOR}-apple-macosx${CMAKE_OSX_DEPLOYMENT_TARGET}")
endif()
