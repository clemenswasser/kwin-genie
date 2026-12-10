# SPDX-FileCopyrightText: 2026 Clemens Wasser
# SPDX-License-Identifier: GPL-2.0-or-later

# KWin plugins have no stable ABI, so the package is pinned to the exact kwin-libs build it was
# compiled against (%%_kwin_evr comes from kwin-devel's macros.kwin). That EVR is folded into Release
# so each rebuild for a new KWin is a newer package. Parsing therefore requires kwin-devel.
%{!?_kwin_evr:%{error:kwin-devel must be installed to parse this spec}}

Name:           kwin-effect-genie
Version:        1.1.3
Release:        1.kwin%{gsub %{_kwin_evr} - .}
Summary:        Genie window minimize effect for KWin, modeled on macOS

License:        GPL-2.0-or-later
URL:            https://github.com/clemenswasser/kwin-genie
Source0:        %{url}/archive/v%{version}/kwin-genie-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  extra-cmake-modules
BuildRequires:  kwin-devel
BuildRequires:  qt6-qtbase-devel
BuildRequires:  kf6-kcoreaddons-devel
BuildRequires:  libdrm-devel
BuildRequires:  libepoxy-devel

Requires:       kwin-libs%{?_isa} = %{_kwin_evr}

%description
Native KWin effect plugin reproducing the macOS genie minimize/restore
animation. Select it under System Settings > Animations > Window minimize.

%prep
%autosetup -n kwin-genie-%{version}

%build
%cmake
%cmake_build

%check
# The *_matrix tests need a running KWin/OpenGL compositor.
%ctest -E '_matrix$'

%install
%cmake_install

%files
%license LICENSE
%doc README.md
%{_qt6_plugindir}/kwin/effects/plugins/genie.so

%changelog
* Thu Dec 10 2026 Clemens Wasser - 1.1.3-1
- Initial package
