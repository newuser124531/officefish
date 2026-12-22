cmake_minimum_required(VERSION 3.22)
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/packaging/harbour-officefish.spec" officefish_version
    REGEX "^Version:[ 	]+" LIMIT_COUNT 1)
string(REGEX REPLACE "^Version:[ 	]+" "" officefish_version "${officefish_version}")
project(OfficeFish VERSION ${officefish_version} LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
find_package(Qt5 5.6 REQUIRED COMPONENTS Core DBus Gui Qml Quick)
find_package(PkgConfig REQUIRED)
pkg_check_modules(SAILFISH REQUIRED IMPORTED_TARGET sailfishapp)

set(OFFICEFISH_VENDOR "" CACHE PATH "OfficeFish build dependencies")
set(OFFICEFISH_LICENCE_DIR "${OFFICEFISH_VENDOR}/licenses" CACHE PATH "Staged runtime licence notices")
set(OFFICEFISH_ENGINE_DIR "/usr/libexec/harbour-officefish/engine" CACHE STRING "Installed engine directory")
set(OFFICEFISH_RUNTIME_DIR "${OFFICEFISH_ENGINE_DIR}" CACHE PATH "Prepared Euro-Office runtime")
set(CORE_SOURCE_DIR "${OFFICEFISH_VENDOR}/core-source" CACHE PATH "Euro-Office core headers")
set(CORE_LIBS_DIR "${OFFICEFISH_VENDOR}/core/bin" CACHE PATH "Euro-Office shared libraries")
add_subdirectory("${OFFICEFISH_VENDOR}/editors-engine" upstream-engine)
set_target_properties(eoengine PROPERTIES AUTOMOC OFF INSTALL_RPATH "$ORIGIN")

add_library(source_parsers STATIC
    third_party/tree-sitter/src/lib.c
    third_party/tree-sitter-python/src/parser.c
    third_party/tree-sitter-python/src/scanner.c
    third_party/md4c/md4c.c third_party/md4c/md4c-html.c third_party/md4c/entity.c)
set_target_properties(source_parsers PROPERTIES AUTOMOC OFF AUTORCC OFF POSITION_INDEPENDENT_CODE ON)
target_include_directories(source_parsers
    PUBLIC third_party/tree-sitter/include third_party/md4c
    PRIVATE third_party/tree-sitter/src third_party/tree-sitter-python/src)

add_executable(harbour-officefish src/main.cpp src/activation.cpp src/activation.h src/localfile.h src/office.cpp src/office.h
    src/documentworker.cpp src/documentworker.h src/documentinput.cpp src/documentinput.h src/resources.qrc
    src/sourcefile.cpp src/sourcefile.h src/sourcestyler.cpp src/sourcestyler.h)
target_compile_definitions(harbour-officefish PRIVATE OFFICEFISH_ENGINE_DIR="${OFFICEFISH_ENGINE_DIR}"
    OFFICEFISH_VERSION="${PROJECT_VERSION}")
target_link_libraries(harbour-officefish PRIVATE Qt5::Core Qt5::DBus Qt5::Gui Qt5::Qml Qt5::Quick PkgConfig::SAILFISH eoengine source_parsers)
target_link_options(harbour-officefish PRIVATE "LINKER:-rpath-link,${CORE_LIBS_DIR}")
set_target_properties(harbour-officefish PROPERTIES INSTALL_RPATH "${OFFICEFISH_ENGINE_DIR}")

install(TARGETS harbour-officefish RUNTIME DESTINATION bin)
install(TARGETS eoengine LIBRARY DESTINATION libexec/harbour-officefish/engine)
install(DIRECTORY "${OFFICEFISH_RUNTIME_DIR}/"
        DESTINATION libexec/harbour-officefish/engine
        PATTERN "x2t" EXCLUDE)
install(PROGRAMS "${OFFICEFISH_RUNTIME_DIR}/x2t" DESTINATION libexec/harbour-officefish/engine)
install(DIRECTORY qml DESTINATION share/harbour-officefish)
install(FILES packaging/harbour-officefish.desktop DESTINATION share/applications)
install(FILES packaging/harbour-officefish.png DESTINATION share/icons/hicolor/86x86/apps)
install(DIRECTORY "${OFFICEFISH_LICENCE_DIR}/" DESTINATION share/licenses/harbour-officefish)

install(FILES third_party/tree-sitter/LICENSE DESTINATION share/licenses/harbour-officefish/tree-sitter)
install(FILES third_party/tree-sitter/src/unicode/LICENSE
        DESTINATION share/licenses/harbour-officefish/tree-sitter RENAME LICENSE-Unicode)
install(FILES third_party/tree-sitter-python/LICENSE DESTINATION share/licenses/harbour-officefish/tree-sitter-python)
install(FILES third_party/md4c/LICENSE.md DESTINATION share/licenses/harbour-officefish/md4c)
