Name:           harbour-officefish
Version:        0.2.20
Release:        1
Summary:        Offline document editing for Sailfish OS
License:        AGPL-3.0-only
URL:            https://github.com/newuser124531/officefish
Source0:        OfficeFish-%{version}.tar.gz
ExclusiveArch:  aarch64
BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  ninja
BuildRequires:  pkgconfig(sailfishapp)
BuildRequires:  zlib-devel
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5DBus)
BuildRequires:  pkgconfig(Qt5Gui)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
Requires:       sailfishsilica-qt5
Requires:       sailfish-components-pickers-qt5
Requires:       declarative-transferengine-qt5
Requires:       qt5-qtdeclarative-import-multimedia
%global debug_package %{nil}

%description
OfficeFish uses the on-device Euro-Office engine and Sailfish Silica controls.
It opens and edits local office documents without a network service.
The bundled components retain their own licences, which are installed
with the upstream source references.

%prep
%setup -q -n OfficeFish-%{version}

%build
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DOFFICEFISH_VENDOR=%{_officefish_vendor} -DOFFICEFISH_LICENCE_DIR=%{_officefish_licences} \
    -DOFFICEFISH_RUNTIME_DIR=%{_officefish_runtime} -DEO_ENGINE_TOOLS=ON \
    -DOFFICEFISH_ENGINE_SOURCE=%{_officefish_engine_source}
cmake --build build --parallel 2

%install
DESTDIR=%{buildroot} cmake --install build

%check
bash scripts/desktop-mime.sh --check
cmake --build build --parallel 2 --target officefish-format-checks officefish-input-checks officefish-system-checks \
    officefish-engine-converter-check
./build/officefish-format-checks "$PWD"
./build/officefish-input-checks
./build/officefish-system-checks
"%{_officefish_node}" tests/check-page-anchor.cjs qml/DocumentCanvas.qml qml/harbour-officefish.qml
"%{_officefish_node}" tests/check-presentation.cjs qml/PresentationNavigation.js
"%{_officefish_node}" tests/check-word-tools.cjs src/word-tools.js
"%{_officefish_node}" tests/check-offline-tools.cjs packaging/patches/offline-tools.patch
"%{_officefish_node}" tests/check-pdf-object-controls.cjs packaging/patches/editor-interactions.patch
"%{_officefish_node}" tests/check-pdf-direct-editing.cjs "%{_officefish_engine_source}/src/pdf.js"
"%{_officefish_node}" tests/check-slide-object-editing.cjs "%{_officefish_engine_source}/src/engine.js"
"%{_officefish_node}" tests/check-drawing-tracks.cjs "%{_officefish_engine_source}/src/engine.js" "%{_officefish_engine_source}/src/pdf.js"
bash tests/check-rpm-licences.sh "%{buildroot}%{_prefix}/libexec/harbour-officefish/engine" \
    "%{buildroot}%{_datadir}/licenses/%{name}"
bash tests/smoke.sh "%{buildroot}%{_prefix}/libexec/harbour-officefish/engine" \
    "$PWD/build/upstream-engine/eo-render" "%{_officefish_vendor}/document-templates" \
    "%{_officefish_node}" "$PWD/build/officefish-engine-converter-check"

%posttrans
# Stop the watcher left running by older packages in an active Sailfish session.
if command -v systemctl >/dev/null 2>&1 && command -v runuser >/dev/null 2>&1 \
        && uid=$(id -u defaultuser 2>/dev/null); then
    runtime=/run/user/$uid
    bus=$runtime/dbus/user_bus_socket
    [ -S "$bus" ] || bus=$runtime/bus
    if [ -S "$bus" ]; then
        user_systemctl() {
            runuser -u defaultuser -- env XDG_RUNTIME_DIR="$runtime" DBUS_SESSION_BUS_ADDRESS="unix:path=$bus" \
                systemctl --user "$@"
        }
        if user_systemctl --quiet is-active officefish-android-import.path officefish-android-import.service; then
            user_systemctl stop officefish-android-import.path officefish-android-import.service || :
        fi
        user_systemctl daemon-reload || :
    fi
fi

%files
%{_bindir}/%{name}
%{_prefix}/libexec/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/86x86/apps/%{name}.png
%license %{_datadir}/licenses/%{name}
