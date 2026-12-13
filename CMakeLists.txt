cmake_minimum_required(VERSION 3.21)
project(omaset LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 DBus Concurrent Test ShaderTools)
find_package(PkgConfig REQUIRED)
pkg_check_modules(VTERM REQUIRED IMPORTED_TARGET vterm>=0.3)

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB omaset_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM omaset_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(omaset_core STATIC ${omaset_sources})
target_include_directories(omaset_core PUBLIC src)
target_link_libraries(omaset_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::DBus Qt6::Concurrent PkgConfig::VTERM)
target_compile_options(omaset_core PUBLIC -Wall -Wextra)

qt6_add_shaders(omaset_core glass_shaders
  PREFIX "/" BASE "src" GLSL "100 es,120,150,330" NOHLSL NOMSL
  FILES src/backdrop.frag src/picture.frag src/glass.frag src/drop.frag src/refraction.frag)

add_executable(omaset src/main.cpp src/resources.qrc)
target_link_libraries(omaset PRIVATE omaset_core)

# The tests load the real Main.qml, so they carry the resources too.
enable_testing()
add_executable(omaset_tests tests/omaset_tests.cpp src/resources.qrc)
target_link_libraries(omaset_tests PRIVATE omaset_core Qt6::Test)
add_test(NAME omaset_tests COMMAND omaset_tests)
set_tests_properties(omaset_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)

# `cmake --install build --prefix ~/.local` puts the app in the launcher
# before it is packaged; a package installs the same files under /usr.
include(GNUInstallDirs)
install(TARGETS omaset RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES share/omaset.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES share/omaset.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(FILES LICENSE DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/omaset)
add_test(NAME cli COMMAND python3 ${CMAKE_SOURCE_DIR}/tests/cli.py $<TARGET_FILE:omaset>)
