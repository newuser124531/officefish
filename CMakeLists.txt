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
find_package(ZLIB REQUIRED)
pkg_check_modules(SAILFISH REQUIRED IMPORTED_TARGET sailfishapp)

set(OFFICEFISH_VENDOR "" CACHE PATH "OfficeFish build dependencies")
set(OFFICEFISH_LICENCE_DIR "${OFFICEFISH_VENDOR}/licenses" CACHE PATH "Staged runtime licence notices")
set(OFFICEFISH_ENGINE_DIR "/usr/libexec/harbour-officefish/engine" CACHE STRING "Installed engine directory")
set(OFFICEFISH_RUNTIME_DIR "${OFFICEFISH_ENGINE_DIR}" CACHE PATH "Prepared Euro-Office runtime")
set(CORE_SOURCE_DIR "${OFFICEFISH_VENDOR}/core-source" CACHE PATH "Euro-Office core headers")
set(CORE_LIBS_DIR "${OFFICEFISH_VENDOR}/core/bin" CACHE PATH "Euro-Office shared libraries")
set(OFFICEFISH_ENGINE_SOURCE "${OFFICEFISH_VENDOR}/editors-engine" CACHE PATH "Euro-Office engine source")
add_subdirectory("${OFFICEFISH_ENGINE_SOURCE}" upstream-engine)
set_target_properties(eoengine PROPERTIES AUTOMOC OFF INSTALL_RPATH "$ORIGIN")
# The pinned core exports its Office format checker from the converter library.
target_link_libraries(eoengine PRIVATE "${CORE_LIBS_DIR}/libx2tlib.so")
target_link_options(eoengine PRIVATE "LINKER:-z,defs" "LINKER:-rpath-link,${CORE_LIBS_DIR}")
if(TARGET eo-render)
    target_link_options(eo-render PRIVATE "LINKER:-rpath-link,${CORE_LIBS_DIR}")
endif()

add_library(source_parsers STATIC
    third_party/tree-sitter/src/lib.c
    third_party/tree-sitter-python/src/parser.c
    third_party/tree-sitter-python/src/scanner.c
    third_party/tree-sitter-javascript/src/parser.c third_party/tree-sitter-javascript/src/scanner.c
    third_party/tree-sitter-typescript/typescript/src/parser.c third_party/tree-sitter-typescript/typescript/src/scanner.c
    third_party/tree-sitter-typescript/tsx/src/parser.c third_party/tree-sitter-typescript/tsx/src/scanner.c
    third_party/libyaml/src/api.c third_party/libyaml/src/reader.c
    third_party/libyaml/src/parser.c third_party/libyaml/src/scanner.c
    third_party/md4c/md4c.c third_party/md4c/md4c-html.c third_party/md4c/entity.c)
set_target_properties(source_parsers PROPERTIES AUTOMOC OFF AUTORCC OFF POSITION_INDEPENDENT_CODE ON)
target_include_directories(source_parsers
    PUBLIC third_party/tree-sitter/include third_party/md4c third_party/libyaml/include third_party/tomlplusplus
    PRIVATE third_party/tree-sitter/src third_party/tree-sitter-typescript/typescript/src)
target_compile_definitions(source_parsers PRIVATE YAML_VERSION_MAJOR=0 YAML_VERSION_MINOR=2
    YAML_VERSION_PATCH=5 YAML_VERSION_STRING="0.2.5")

add_executable(harbour-officefish src/main.cpp src/activation.cpp src/activation.h src/localfile.h src/office.cpp src/office.h
    src/documenttemplate.cpp src/documenttemplate.h src/slidehandout.cpp src/slidehandout.h src/fixedtext.cpp src/fixedtext.h
    src/uilanguage.cpp src/uilanguage.h
    src/conversionprocess.cpp src/conversionprocess.h
    src/documentworker.cpp src/documentworker.h src/filepublish.cpp src/filepublish.h src/documentinput.cpp src/documentinput.h src/recovery.cpp src/recovery.h src/resources.qrc
    src/formats.cpp src/formats.h src/textencoding.cpp src/textencoding.h src/delimited.cpp src/delimited.h src/workbookcheck.cpp src/workbookcheck.h src/configsyntax.cpp src/configsyntax.h src/sourcefile.cpp src/sourcefile.h src/sourcesearch.cpp src/sourcesearch.h src/sourcestyler.cpp src/sourcestyler.h)
target_compile_definitions(harbour-officefish PRIVATE OFFICEFISH_ENGINE_DIR="${OFFICEFISH_ENGINE_DIR}"
    OFFICEFISH_EXAMPLE_DIR="${CMAKE_INSTALL_PREFIX}/share/harbour-officefish/examples"
    OFFICEFISH_NOTICE_DIR="${CMAKE_INSTALL_PREFIX}/share/licenses/harbour-officefish"
    OFFICEFISH_VERSION="${PROJECT_VERSION}")
target_link_libraries(harbour-officefish PRIVATE Qt5::Core Qt5::DBus Qt5::Gui Qt5::Qml Qt5::Quick PkgConfig::SAILFISH eoengine source_parsers ZLIB::ZLIB)
target_link_options(harbour-officefish PRIVATE "LINKER:-rpath-link,${CORE_LIBS_DIR}")
set_target_properties(harbour-officefish PROPERTIES INSTALL_RPATH "${OFFICEFISH_ENGINE_DIR}")

install(TARGETS harbour-officefish RUNTIME DESTINATION bin)
install(TARGETS eoengine LIBRARY DESTINATION libexec/harbour-officefish/engine)
install(DIRECTORY "${OFFICEFISH_RUNTIME_DIR}/"
        DESTINATION libexec/harbour-officefish/engine
        PATTERN "x2t" EXCLUDE)
install(PROGRAMS "${OFFICEFISH_RUNTIME_DIR}/x2t" DESTINATION libexec/harbour-officefish/engine)
install(DIRECTORY qml DESTINATION share/harbour-officefish)
install(FILES tests/fixtures/p0-layout.docx tests/fixtures/p0-workbook.xlsx tests/fixtures/slide-deck.pptx
    tests/fixtures/rotated-form.pdf tests/fixtures/format-sample.xps tests/fixtures/outline-sample.djvu
    DESTINATION share/harbour-officefish/examples)
install(FILES packaging/harbour-officefish.desktop DESTINATION share/applications)
install(FILES packaging/harbour-officefish.png DESTINATION share/icons/hicolor/86x86/apps)
install(DIRECTORY "${OFFICEFISH_LICENCE_DIR}/" DESTINATION share/licenses/harbour-officefish)

install(FILES third_party/tree-sitter/LICENSE DESTINATION share/licenses/harbour-officefish/tree-sitter)
install(FILES third_party/tree-sitter/src/unicode/LICENSE
        DESTINATION share/licenses/harbour-officefish/tree-sitter RENAME LICENSE-Unicode)
install(FILES third_party/tree-sitter-python/LICENSE DESTINATION share/licenses/harbour-officefish/tree-sitter-python)
foreach(grammar tree-sitter-javascript tree-sitter-typescript tomlplusplus)
    install(FILES third_party/${grammar}/LICENSE DESTINATION share/licenses/harbour-officefish/${grammar})
endforeach()
install(FILES third_party/libyaml/License DESTINATION share/licenses/harbour-officefish/libyaml)
install(FILES third_party/md4c/LICENSE.md DESTINATION share/licenses/harbour-officefish/md4c)

# Run the same format, codec and preview code used by the app during RPM %check.
add_executable(officefish-format-checks EXCLUDE_FROM_ALL tests/check-formats.cpp
    src/documenttemplate.cpp src/slidehandout.cpp src/fixedtext.cpp
    src/formats.cpp src/textencoding.cpp src/delimited.cpp src/configsyntax.cpp src/sourcefile.cpp src/sourcesearch.cpp src/workbookcheck.cpp src/recovery.cpp src/filepublish.cpp src/resources.qrc)
target_include_directories(officefish-format-checks PRIVATE src)
target_link_libraries(officefish-format-checks PRIVATE Qt5::Core Qt5::Gui source_parsers ZLIB::ZLIB)

add_executable(officefish-input-checks EXCLUDE_FROM_ALL
    tests/check-documentinput.cpp src/documentinput.cpp src/documentinput.h)
target_include_directories(officefish-input-checks PRIVATE src)
target_link_libraries(officefish-input-checks PRIVATE Qt5::Core Qt5::Gui Qt5::Quick)

find_package(Threads REQUIRED)
add_executable(officefish-system-checks EXCLUDE_FROM_ALL
    tests/check-system.cpp src/conversionprocess.cpp src/uilanguage.cpp src/uilanguage.h src/resources.qrc)
target_include_directories(officefish-system-checks PRIVATE src)
target_link_libraries(officefish-system-checks PRIVATE Qt5::Core Threads::Threads)

add_executable(officefish-engine-converter-check EXCLUDE_FROM_ALL tests/check-engine-converter.cpp)
target_link_libraries(officefish-engine-converter-check PRIVATE Qt5::Core eoengine)
target_link_options(officefish-engine-converter-check PRIVATE "LINKER:-rpath-link,${CORE_LIBS_DIR}")
