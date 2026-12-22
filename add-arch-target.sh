#!/bin/bash
# add-arch-target.sh - adds an Arch Linux (pacman) target "archpup64" to Woof-CE
# Run from the root of your woof-CE fork:   bash add-arch-target.sh
# Creates: woof-distro/x86_64/arch/archpup64/  +  .github/workflows/arch-archpup.yml
# Patches: woof-code/0setup, woof-code/2createpackages, woof-code/3builddistro
set -e
[ -d woof-code ] && [ -d woof-distro ] || { echo "Run this inside the woof-CE folder"; exit 1; }
T=woof-distro/x86_64/arch/archpup64
TRIXIE=woof-distro/x86_64/debian/trixie64
mkdir -p $T/support/arch

# ---------- DISTRO_SPECS ----------
cat > $T/DISTRO_SPECS <<'EOF'
#One or more words that identify this distribution:
DISTRO_NAME='ArchPup64'
#version number of this distribution:
DISTRO_VERSION=27.0
#The distro whose binary packages were used to build this distribution:
DISTRO_BINARY_COMPAT='arch'
#Prefix for some filenames: exs: archpup64save.2fs, archpup64-27.0.sfs
DISTRO_FILE_PREFIX='archpup64'
#The version of the distro whose binary packages were used to build this distro:
DISTRO_COMPAT_VERSION='rolling'
#the kernel pet package used:
DISTRO_KERNEL_PET='Huge_Kernel'
DISTRO_XORG_AUTO='yes'
DISTRO_DB_SUBNAME='archpup64'
DISTRO_TARGETARCH='x86_64'
NO_MULTIARCH_SYMLINK=1
EOF

# ---------- DISTRO_COMPAT_REPOS-arch ----------
cat > $T/DISTRO_COMPAT_REPOS-arch <<'EOF'
#----------------------
#PKG_DOCS_DISTRO_COMPAT - where to download the compat-distro pkgs databases from
#---------------------
# 1|2|3
#   1 - domain. for testing the url.
#   2 - full URI of the database file (pacman repo db).
#   3 - name of db file when local and after being processed into standard format

PKG_DOCS_DISTRO_COMPAT="
z|https://geo.mirror.pkgbuild.com/core/os/${DISTRO_TARGETARCH}/core.db|Packages-${DISTRO_BINARY_COMPAT}-core
z|https://geo.mirror.pkgbuild.com/extra/os/${DISTRO_TARGETARCH}/extra.db|Packages-${DISTRO_BINARY_COMPAT}-extra
"

#-------------------
#REPOS_DISTRO_COMPAT - mirrors. The db "path" field is e.g. core/os/x86_64
#-------------------
REPOS_DISTRO_COMPAT="
z|https://geo.mirror.pkgbuild.com|Packages-${DISTRO_BINARY_COMPAT}-*
z|https://mirror.rackspace.com/archlinux|Packages-${DISTRO_BINARY_COMPAT}-*
z|https://mirrors.kernel.org/archlinux|Packages-${DISTRO_BINARY_COMPAT}-*
"

#---------------
# fix variables
#---------------
PKG_DOCS_DISTRO_COMPAT="$(echo "$PKG_DOCS_DISTRO_COMPAT" | sed '/^$/d' | tr '\n' ' ' | sed 's% $%%')"
REPOS_DISTRO_COMPAT="$(echo "$REPOS_DISTRO_COMPAT" | sed '/^$/d' | tr '\n' ' ' | sed 's% $%%')"
EOF

# ---------- arch0setup (pacman db -> Puppy db) ----------
cat > $T/support/arch/arch0setup <<'ARCH0EOF'
#!/bin/sh
# ArchPup: convert an Arch Linux pacman repo db (core.db / extra.db)
# into the Puppy PPM/Woof-CE package database format.
# Called by woof-code/0setup as: support/arch/arch0setup Packages-arch-core
. ./DISTRO_SPECS
DBFILE="${1:-$ONE_PKGLISTS_COMPAT}"
REPO="${DBFILE#Packages-${DISTRO_BINARY_COMPAT}-}"   # core | extra
TMPD=/tmp/archdb-$REPO
rm -rf "$TMPD"; mkdir -p "$TMPD"
echo "Extracting Arch '$REPO' database..."
tar -xf "${DBFILE}pre" -C "$TMPD" || { echo "ERROR: cannot extract ${DBFILE}pre"; exit 1; }
echo "Converting Arch '$REPO' database to Puppy format..."
find "$TMPD" -name desc -type f | sort | while read -r d; do
  awk -v repo="$REPO" -v arch="$DISTRO_TARGETARCH" -v cd="$DISTRO_BINARY_COMPAT" -v cr="$DISTRO_COMPAT_VERSION" '
    /^%[A-Z0-9]+%$/ { sec=$0; next }
    /^$/ { sec=""; next }
    sec=="%FILENAME%" { fn=$0 }
    sec=="%NAME%"     { name=$0 }
    sec=="%VERSION%"  { ver=$0 }
    sec=="%DESC%"     { desc=$0 }
    sec=="%ISIZE%"    { size=int($0/1024) }
    sec=="%DEPENDS%"  {
      dep=$0; sub(/[<>=].*/, "", dep)
      if (dep !~ /\.so$/ && dep != "") deps = deps (deps ? "," : "") "+" dep
    }
    END {
      gsub(/[|,]/, " ", desc); if (desc=="") desc="no description provided"
      pv=ver; rel=ver; sub(/-[^-]*$/, "", pv); sub(/^.*-/, "", rel)
      printf "%s-%s|%s|%s|%s|Uncategorized|%dK|%s/os/%s|%s|%s|%s|%s|%s||\n", name, ver, name, pv, rel, size, repo, arch, fn, deps, desc, cd, cr
    }' "$d"
done > "$DBFILE"
rm -rf "$TMPD"
echo "Done: $(wc -l < "$DBFILE") packages in $DBFILE"
ARCH0EOF
chmod +x $T/support/arch/arch0setup

# ---------- package list ----------
cat > $T/DISTRO_PKGS_SPECS-arch-rolling <<'SPECSEOF'
#ArchPup64

#w469 fallbacks when looking for pet pkgs (space-separated list)...
FALLBACKS_COMPAT_VERSIONS='14.2'

#PKGS_SPECS_TABLE table format:
#will pkg be in puppy-build.
#    Generic name for pkg. Note: PET packages, if exist, use this name.
#            Comma-separated list of compatible-distro pkg(s). '-' prefix, exclude.
#            Must be exact name-only of pkg, else '*' on end is wildcard to search full name.
#            Empty field, then use PET pkg.
#                                    How the package will get split up in woof (optional redirection '>' operator).
#                                    Missing field, it goes into exe. Can also redirect >null, means dump it.
#yes|abiword|iceword,iceword-plugins|exe,dev,doc,nls

#example showing wildcard. finds all full pkg names with 'gcc-4.3*',
#but, exclude any 'gcc-4.3-doc*' matches...
#yes|gcc|gcc,gcc-4.3*,-gcc-4.3-doc*|exe,dev,doc,nls

# PETBUILDS are set in _00build.conf

PKGS_SPECS_TABLE='
no|915resolution||exe,dev,doc,nls
yes|a52dec|a52dec|exe,dev,doc,nls
no|abiword||exe,dev,doc,nls
yes|acl|acl|exe,dev,doc,nls
no|acpid-busibox||exe									# moved to root-fs packages
yes|adwaita-icon-theme|adwaita-icon-theme|exe,dev,doc,nls
yes|alsa-lib|alsa-lib|exe,dev,doc,nls
yes|alsa-utils|alsa-utils|exe,dev,doc,nls
no|alsaequal||exe,dev
yes|apr|apr|exe>dev,dev,doc,nls
yes|apr-util|apr-util|exe>dev,dev,doc,nls
yes|arp-scan|arp-scan|exe,dev
yes|aspell|aspell|exe,dev,doc,nls
yes|atk|at-spi2-core|exe,dev,doc,nls
yes|atkmm|atkmm|exe,dev,doc,nls
yes|attr|attr|exe,dev,doc,nls
yes|audiofile|audiofile|exe,dev,doc,nls
yes|autoconf|autoconf|exe>dev,dev,doc,nls
yes|automake|automake|exe>dev,dev,doc,nls
yes|avahi-libs|avahi|exe,dev,doc,nls
yes|bash|bash|exe,dev,doc,nls
yes|bc|bc|exe,dev>null,doc,nls
no|bcrypt||exe,dev
no|bdb|db44|exe,dev,doc,nls
no|bdb48|db48|exe,dev,doc,nls
no|bin86|bin|exe>dev,dev,doc,nls
yes|binutils|binutils|exe>dev,dev,doc,nls
yes|bison|bison|exe>dev,dev,doc,nls
yes|boost|boost|exe>dev,dev,doc,nls
yes|brotli|brotli|exe,dev,doc,nls
no|busybox|busybox|exe,dev>null,doc,nls					# overwritten by petbuild
yes|bzip2|bzip2|exe,dev,doc,nls
yes|ca-certificates|ca-certificates|exe,dev,doc,nls
yes|cairo|cairo|exe,dev,doc,nls
yes|cairomm|cairomm|exe,dev,doc,nls
yes|caps|caps|exe,dev
yes|cdrtools|cdrtools|exe,dev,doc,nls
no|CellWriter||exe,dev,doc,nls
yes|cifs-utils|cifs-utils|exe,dev,doc,nls
yes|cmake|cmake,cppdap,libidn|exe>dev,dev,doc,nls
yes|copy-fast||exe
yes|coreutils|coreutils|exe,dev>null,doc,nls
yes|cpio|cpio|exe,dev>null,doc,nls
no|crda|crda|exe,dev,doc,nls
yes|cryptsetup|cryptsetup|exe
yes|cups|cups,libcups|exe,dev,doc>exe,nls
yes|cups-filters|cups-filters,libcupsfilters,libppd|exe,dev,doc,nls
yes|curl|curl,c-ares|exe,dev,doc,nls
yes|curlftpfs|curlftpfs|exe,dev
yes|cvs|cvs|exe>dev,dev,doc,nls
yes|cyrus-sasl2|cyrus-sasl|exe,dev,doc,nls
yes|dbus-glib|dbus-glib|exe,dev,doc,nls|+dbus
yes|dbus|dbus|exe,dev,doc,nls|+lsb-base
yes|dconf|dconf|exe,dev,doc,nls
yes|dejavu_fonts|ttf-dejavu|exe,dev,doc,nls
yes|desk_icon_theme_blue_moon_Slacko||exe
yes|desk_icon_theme_stardust||exe
yes|desk_icon_theme_zabuton||exe
yes|desktop-file-utils|desktop-file-utils|exe,dev,doc,nls
yes|device-mapper|device-mapper|exe,dev,doc,nls
yes|dhcpcd|dhcpcd|exe,dev,doc,nls
yes|dialog|dialog|exe,dev>null,doc,nls
yes|dictd|dictd|exe,dev
no|didiwiki||exe,dev
yes|diffstat|diffstat|exe,dev>null,doc,nls
yes|diffutils|diffutils|exe,dev>null,doc,nls
no|disktype||exe,dev>null,doc,nls
yes|djvulibre|djvulibre|exe,dev,doc,nls
yes|dmidecode|dmidecode|exe,dev>null,doc,nls
yes|dosfstools|dosfstools|exe,dev>null,doc,nls
no|dpkg-deb||exe,dev>null,doc,nls
yes|dvdauthor|dvdauthor|exe,dev,doc,nls 	# ponce
yes|dvd+rwtools|dvd+rw-tools|exe,dev,doc,nls
yes|e2fsprogs|e2fsprogs|exe,dev,doc,nls| #util-linux-ng has libuuid,libblkid replacing those in e2fsprogs...
yes|efivar|efivar|exe,dev,doc
no|eject|eject|exe,dev>null,doc,nls
yes|elfutils|elfutils,libelf|exe,dev,doc,nls
no|elogind||exe,dev,doc,nls
yes|enchant|enchant|exe,dev,doc,nls
no|esound|esound|exe,dev,nls,doc
yes|ethtool|ethtool|exe,dev>null,doc,nls
yes|eudev|systemd,systemd-libs|exe,dev,doc,nls
yes|evince|evince|exe,dev,doc,nls
yes|exfatprogs|exfatprogs|exe,dev,doc,nls
yes|exfat-utils|exfat-utils|exe,dev,doc,nls
yes|exiv2|exiv2,libinih|exe,dev,doc,nls
yes|expat|expat|exe,dev,doc,nls
yes|f2fs-tools|f2fs-tools|exe,dev,doc
yes|faad2|faad2|exe,dev,doc,nls
no|fdk-aac||exe,dev
yes|ffconvert||exe
yes|libffi|libffi|exe,dev,doc,nls
yes|ffmpeg|ffmpeg|exe,dev,doc,nls
yes|file|file|exe,dev,doc,nls
yes|findutils|findutils|exe,dev>null,doc,nls
no|firewallstatus||exe,dev					# petbuild
yes|flac|flac|exe,dev,doc,nls
yes|flex|flex|exe>dev,dev,doc,nls
no|flsynclient||exe,dev
no|fltk||exe>dev,dev,doc>dev,nls
yes|font-util|xorg-font-util|exe,dev,doc,nls
no|fpm2||exe,dev,doc
no|freememapplet||exe,dev
yes|freetype|freetype2|exe,dev,doc,nls
yes|fribidi|fribidi|exe,dev,doc,nls
yes|frugalpup||exe,dev,doc,nls
yes|fuse|fuse2|exe,dev,doc>null,nls
yes|galculator|galculator|exe,dev
no|gamin||exe,dev,doc,nls
yes|gawk|gawk|exe,dev,doc,nls
yes|gcc_dev|gcc,libgcc,libstdc++,gcc-go,gmp,elfutils,libmpc,libisl|exe>dev,dev,doc,nls
yes|gcc_lib|gcc,libgcc,libstdc++|exe,dev>null,doc>null,nls>null
yes|gc|gc|exe,dev,doc,nls
no|gcolor2||exe,dev
no|GConf|GConf|exe,dev,doc,nls
yes|gdb|gdb|exe>dev,dev,doc,nls
yes|gdbm|gdbm|exe,dev,doc,nls
yes|gdk-pixbuf|gdk-pixbuf2|exe,dev,doc,nls
no|gdmap||exe,dev>null,doc,nls
yes|geany|geany|exe,dev,doc,nls
no|gecko-mediaplayer||exe,dev>null,doc,nls
no|getcurpos||exe,dev
yes|get_libreoffice||exe
yes|gettext-void|gettext|exe,dev,doc,nls
yes|gettext-tools|gettext|exe>dev,dev,doc,nls
no|gexec||exe,dev>null,doc,nls
no|gftp||exe,dev>null,doc,nls
yes|ghostscript|ghostscript,libpaper,jbig2dec|exe,dev,doc,nls
yes|git|git|exe>dev,dev,doc>dev,nls>dev
yes|glade3|glade|exe>dev,dev,doc,nls
yes|glib|glib2|exe,dev,doc,nls
yes|glibc|glibc,libxcrypt,glibc-locales,tzdata,rpcsvc-proto|exe,dev,doc,nls
yes|glibc_locales|glibc,glibc-locales,tzdata|exe,dev,doc,nls>exe| #slackware glibc-i18n- does not have enough files, need to extract from full glibc...
yes|glibmm|glibmm|exe,dev,doc,nls
yes|glib-networking|glib-networking|exe,dev,doc,nls
no|gmeasures||exe,dev>null,doc,nls
yes|gmp|gmp|exe,dev,doc,nls
no|gmtk||exe,dev,doc,nls
no|gnome-icon-theme||exe>dev,dev,doc,nls| #too bloated for main fs so send to devx, needed to compile some progs
no|gnome-menus||exe,dev,doc,nls			# petbuild
no|gnome-mplayer||exe,dev,doc,nls
no|gnumeric||exe,dev,doc,nls
yes|gnutls|gnutls,nettle,p11-kit|exe,dev,doc,nls
no|goffice||exe,dev,doc,nls
yes|gparted|gparted,parted|exe,dev,doc,nls
yes|gperf|gperf|exe>dev,dev,doc,nls
yes|gpgme|gpgme,gpgmepp,libgpg-error,libassuan|exe,dev,doc,nls
yes|gphoto2|gphoto2|exe,dev
no|gphotofs||exe,dev
no|gpicview|gpicview|exe,dev,doc,nls			# ponce
yes|gptfdisk|gptfdisk|exe,doc,dev,nls
yes|graphite|graphite|exe,dev,doc,nls
yes|grep|grep|exe,dev>null,doc,nls
yes|groff|groff|exe>dev,dev,doc,nls
yes|grub2_efi||exe
yes|grub4dos||exe
yes|gsettings-desktop-schemas|gsettings-desktop-schemas|exe,dev,doc,nls
no|gtkdialog||exe,dev,doc>dev				# petbuild
no|gtk+|libffi|exe,dev,doc,nls   # gtk2 is not in Arch repos any more
yes|gtk+3|gtk3,at-spi2-core,libcolord,libgusb,gtkmm3|exe,dev,doc,nls
no|gtklp||exe,dev,doc,nls						# .deb
no|gtkmm2||exe,dev,doc,nls   # gtk2 is not in Arch repos any more
no|gtksourceview||exe,dev,doc,nls
no|gtk_theme_flat_grey_rounded||exe	# petbuild
no|gtk_theme_gradient_grey||exe			# petbuild
yes|gtk_theme_rockstar||exe
yes|gtk_theme_ShallowThought||exe
yes|gtk-update-icon-cache|gtk-update-icon-cache|exe,dev,doc,nls
yes|guile|guile|exe,dev,doc,nls
yes|gutenprint|gutenprint|exe,dev,doc,nls
yes|gxmessage|gxmessage|exe,dev,doc,nls| #use my pet, as has xmessage symlink to gxmessage.
yes|gzip|gzip|exe,dev>null,doc,nls
no|hardinfo||exe,dev,doc,nls|+libsoup3
yes|harfbuzz|harfbuzz|exe,dev,doc,nls
no|hexchat||exe,dev,doc,nls
no|hiawatha||exe,dev
yes|hicolor-icon-theme|hicolor-icon-theme|exe,dev>null,doc,nls
no|homebank||exe,doc>exe,dev>null,nls
no|hotplug2stdout||exe,dev
yes|htop|htop|exe,dev
yes|hunspell-en-us||exe
yes|hunspell|hunspell|exe,dev,doc,nls
yes|icu4c|icu|exe,dev,doc,nls
yes|imake|imake|exe>dev,dev,doc,nls
no|inkscapelite||exe,dev,doc,nls
yes|inotify-tools|inotify-tools|exe,dev,doc,nls
no|installwatch||exe
yes|intltool|intltool|exe>dev,dev,doc,nls
yes|inxi||exe,dev,doc
yes|iptables|iptables|exe,dev,doc,nls
no|isomaster||exe,dev,doc,nls
yes|iw|iw|exe,dev,doc,nls
yes|jasper|jasper|exe,dev,doc,nls
yes|jbigkit-libs|jbigkit|exe,dev,doc,nls
yes|json-glib|json-glib|exe,dev,doc,nls
yes|judy|judy|exe>dev,dev,doc,nls
yes|jwm|jwm,dav1d|exe,dev,doc,nls
yes|keyutils|keyutils|exe,dev,doc,nls
yes|kernel_headers_musl||exe>dev
yes|kmod|kmod|exe,dev,doc,nls
no|krb5|krb5,lmdb|exe,dev,doc,nls
yes|lame|lame|exe,dev,doc,nls
yes|lcms|lcms2|exe,dev,doc,nls
yes|leafpad|l3afpad|exe,dev,doc,nls			# ponce
yes|less|less|exe,dev>null,doc,nls
yes|libaio|libaio|exe,dev,doc,nls
yes|libao|libao|exe,dev,doc,nls
yes|libarchive|libarchive|exe,dev,doc,nls
no|libart||exe,dev,doc,nls
yes|libatomic|libatomic|exe,dev,doc,nls
yes|libbluray|libbluray|exe,dev
yes|libcap|libcap|exe,dev,doc,nls
yes|libcap-ng|libcap-ng|exe,dev,doc,nls
yes|libcddb|libcddb|exe,dev,doc,nls
yes|libcdio|libcdio|exe,dev,doc,nls
yes|libcdio-paranoia|libcdio-paranoia|exe,dev,doc,nls
yes|libconfig|libconfig|exe,dev,doc,nls
no|libcroco||exe,dev,doc,nls
yes|libdaemon|libdaemon|exe,dev,doc,nls
yes|libdatrie|libdatrie|exe,dev,doc,nls
no|libdb||exe,dev,doc,nls
yes|libdc1394|libdc1394|exe,dev,doc,nls
no|libdv|libdv|exe,dev,doc,nls
yes|libdvdcss|libdvdcss|exe,dev,doc,nls
yes|libdvdnav|libdvdnav|exe,dev,doc,nls
no|libdvdplay|libdvdplay|exe,dev,doc,nls
yes|libdvdread|libdvdread|exe,dev,doc,nls				# reverted
yes|libedit|libedit|exe,dev,doc,nls
yes|libepoxy|libepoxy|exe,dev,doc,nls
yes|libev|libev|exe,dev,doc,nls
yes|libevdev|libevdev|exe,dev,doc,nls
yes|libevent|libevent|exe,dev,doc,nls
no|libexif-gtk||exe,dev,doc,nls
yes|libexif|libexif|exe,dev,doc,nls
yes|libgbm|mesa|exe,dev,doc,nls
yes|libgcrypt|libgcrypt|exe,dev,doc,nls
yes|libgif|giflib|exe,dev,doc,nls
no|libglade2|libglade|exe,dev,doc,nls
no|libglapi|libglapi|exe,dev,doc,nls          #now in mesa
no|libgnomecanvas||exe,dev,doc,nls
no|libgnomecups||exe,dev,doc,nls
no|libgnomeprint||exe,dev,doc,nls
no|libgnomeprintui||exe,dev,doc,nls
yes|libgo|libgo|exe>dev,dev,doc,nls
yes|libgphoto2|libgphoto2|exe,dev,doc,nls
yes|libgsf|libgsf|exe,dev,doc,nls
no|libgtkhtml||exe,dev,doc,nls
yes|libgudev|libgudev|exe,dev,doc,nls
yes|libical|libical|exe,dev,doc,nls
yes|libid3tag|libid3tag|exe,dev,doc,nls
no|libidl|libidl|exe,dev,doc,nls
yes|libidn|libidn|exe,dev,doc,nls
yes|libidn2|libidn2|exe,dev,doc,nls
yes|libieee1284|libieee1284|exe,dev,doc,nls
yes|libjpeg-turbo|libjpeg-turbo|exe,dev,doc,nls
yes|libkeyutils|keyutils|exe,dev,doc,nls
yes|libldap|libldap|exe,dev,doc,nls
yes|libltdl|libtool|exe,dev,doc,nls
yes|liblz4|lz4|exe,dev,doc,nls
yes|liblzma|xz|exe,dev,doc,nls
yes|libmad|libmad|exe,dev,doc,nls
yes|libmagic|file|exe,dev,doc,nls
yes|libmng|libmng|exe,dev,doc,nls
yes|libmnl|libmnl|exe,dev,doc,nls
yes|libmtp|libmtp|exe,dev,doc,nls
yes|libnetfilter_conntrack|libnetfilter_conntrack|exe,dev,doc,nls
yes|libnfnetlink|libnfnetlink|exe,dev,doc,nls
yes|libnftnl|libnftnl|exe,dev,doc,nls
yes|libnl3|libnl|exe,dev,doc,nls
no|libnl|libnl|exe,dev,doc,nls
yes|libnotify|libnotify|exe,dev,doc,nls
yes|libnsl|libnsl|exe,dev,doc,nls
yes|libofx|libofx|exe,dev,doc,nls
yes|libogg|libogg|exe,dev,doc,nls
no|liboil||exe,dev,doc,nls
yes|libpcap|libpcap|exe,dev,doc,nls
yes|libpciaccess|libpciaccess|exe,dev,doc,nls
yes|libpcre2|pcre2|exe,dev,doc,nls
yes|libpcrecpp|pcre|exe>dev,dev,doc,nls
yes|libpng|libpng|exe,dev,doc,nls
yes|libproxy|libproxy,duktape|exe,dev,doc,nls
yes|libpsl|libpsl|exe,dev,doc,nls
no|libpthread-stubs|libpthread-stubs|exe>dev,dev,doc,nls
yes|libquadmath|libquadmath|exe,dev,doc,nls
yes|libraw1394|libraw1394|exe,dev,doc,nls
yes|librsvg|librsvg|exe,dev,doc,nls
yes|libsasl|libsasl|exe,dev,doc,nls
yes|libsensors|lm_sensors|exe,dev,doc,nls
yes|libsigc++|libsigc++|exe,dev,doc,nls
yes|libsigsegv|libsigsegv|exe,dev,doc,nls
yes|libsndfile|libsndfile,mpg123|exe,dev,doc,nls
yes|libsodium|libsodium|exe,dev,doc,nls
yes|libsoup|libsoup3,libpsl|exe,dev,doc,nls	# libpsl added 221118
yes|libspectre|libspectre|exe,dev,doc,nls
yes|libssh2|libssh2|exe,dev,doc,nls
yes|libssh|libssh|exe,dev,doc,nls
yes|libtasn1|libtasn1|exe,dev,doc,nls
no|libtermkey||exe,dev,doc,nls
yes|libthai|libthai|exe,dev,doc,nls
yes|libtheora|libtheora|exe,dev,doc,nls
yes|libtirpc|libtirpc|exe,dev,doc,nls
yes|libtool|libtool|exe>dev,dev,doc,nls
no|libtubo||exe,dev,doc,nls
yes|libunbound|unbound|exe,dev,doc,nls
no|libunique|libunique|exe,dev,doc,nls		# ponce
yes|libunistring|libunistring|exe,dev,doc,nls
yes|libunwind|libunwind|exe,dev,doc,nls
yes|libusb1|libusb|exe,dev,doc,nls
yes|libusb-compat|libusb-compat|exe,dev,doc,nls
yes|libutf8proc|libutf8proc|exe>dev,dev,doc,nls
yes|libvorbis|libvorbis|exe,dev,doc,nls
yes|libvpx|libvpx|exe,dev,doc,nls
yes|libwebp|libwebp|exe,dev,doc,nls
yes|libx86|libx86|exe,dev,doc,nls
yes|libxcb_base|libxcb|exe,dev,doc,nls
yes|libXfont2|libxfont2|exe,dev,doc,nls
yes|libxkbcommon|libxkbcommon|exe,dev,doc,nls
yes|libxml2|libxml2|exe,dev,doc,nls
yes|libxshmfence|libxshmfence|exe,dev,doc,nls
yes|libxslt|libxslt|exe,dev,doc,nls
yes|libyaml|libyaml|exe>dev,dev,doc,nls
yes|llvm-cut|llvm-libs|exe,dev>null,doc,nls
yes|libz3|z3|exe,dev>exe,doc,nls
yes|lvm2|lvm2|exe,dev,doc,nls
yes|lz4|lz4|exe,dev,doc,nls
yes|lzlib|lzlib|exe,dev,doc,nls
yes|lzo|lzo|exe,dev,doc,nls
yes|lzop|lzop|exe,dev,doc
yes|m4|m4|exe>dev,dev,doc,nls
yes|make|make|exe>dev,dev,doc,nls
no|man|man|exe>dev,dev,doc,nls
yes|mariadb|mariadb,liburing|exe>dev,dev,doc,nls
yes|mesa|mesa,libglvnd,glew,glu,lm_sensors,mesa-utils|exe,dev,doc,nls
yes|mesa-dri|mesa|exe,dev>exe,doc,nls
no|metamail|metamail|exe,dev>null,doc,nls
no|mhwaveedit||exe,dev,nls
no|mirdir||exe,dev,doc,nls
yes|mit-krb5-libs|krb5|exe,dev,doc,nls
no|mkwallpaper||exe,dev
no|mm_view||exe
yes|mozilla-nss|nss,nspr|exe,dev,doc,nls
yes|mpfr|mpfr|exe,dev,doc,nls
no|MPlayer||exe,dev,doc
no|mpscan||exe,dev
yes|mtools|mtools|exe,dev,doc,nls
no|mtpaint||exe,dev,doc,nls						# petbuild
yes|mtpaint_help||exe
yes|mtr|mtr,jansson|exe
yes|musl|musl|exe>dev
yes|nano|nano|exe,dev,doc,nls
yes|nasm|nasm|exe>dev,dev,doc,nls
yes|nbtscan|nbtscan|exe,dev
yes|ncurses|ncurses|exe,dev,doc,nls
no|neon|neon|exe>dev,dev,doc,nls
no|netmon_wce||exe,dev,doc,nls
yes|netpbm|netpbm|exe,dev,doc,nls
yes|net-tools|net-tools|exe,dev,doc,nls
yes|network_roxapp_samba||exe
yes|nghttp|libnghttp2,libnghttp3,libngtcp2|exe,dev,doc,nls
no|notecase||exe,doc>exe,dev,nls
yes|npapi-sdk|npapi-sdk|exe>dev,dev
yes|ntfs-3g|ntfs-3g|exe,dev,doc,nls
yes|numlockx|numlockx|exe,dev
no|openal-soft||exe,dev
yes|opencore-amr|opencore-amr|exe,dev,doc,nls
yes|openjpeg|openjpeg2|exe,dev,doc,nls
no|openldap-client||exe,dev,doc,nls
yes|OpenSP|opensp|exe,dev,doc,nls
yes|openssh_server|openssh,ldns|exe,dev,doc,nls
yes|openssl|openssl|exe,dev,doc,nls
yes|opus|opus|exe,dev,doc,nls
yes|orc|orc|exe,dev,doc,nls
no|osmo||exe,dev,doc,nls
no|osxcart||exe,dev,doc,nls
no|p_config_libinput||exe
no|p7zip||exe,dev,doc,nls
yes|pam|pam,cracklib,libpwquality|exe,dev,doc,nls
yes|pangomm|pangomm|exe,dev,doc,nls
yes|pango|pango|exe,dev,doc,nls
yes|parcellite|parcellite|exe,dev
yes|parted|parted|exe,dev,doc,nls
yes|patch|patch|exe>dev,dev,doc,nls
yes|pavrecord||exe
yes|pciutils|pciutils|exe,dev,doc,nls
no|pcmciautils|pcmciautils|exe,dev,doc,nls
yes|pcre|pcre|exe,dev,doc,nls
yes|pcurlftp_file_sharing||exe
no|pdiag||exe				# 011218 now in rootfs-packages
yes|pdvdrsab||exe
yes|peasydiff||exe
yes|peasyglue||exe
yes|peasypdf||exe
yes|peasyport||exe
yes|peasyprint||exe
no|peasyscale_64bit||exe
yes|pequalizer||exe
yes|perl|perl|exe>dev,dev,doc,nls
yes|perl_tiny|perl|exe,dev>null,doc>null,nls>null
no|perl-html-parser|perl-html-parser|exe>dev,dev,doc,nls
yes|perl-XML-Parser|perl-xml-parser,perl-file-sharedir,perl-class-inspector|exe>dev,dev,doc,nls
yes|pixman|pixman|exe,dev,doc,nls
no|pjproject||exe>dev,dev
yes|pkgconfig|pkgconf|exe>dev,dev,doc,nls
yes|pmirrorget||exe
no|pmusic_PLUGIN_tray||exe
no|pnscan||exe,dev,doc
yes|polkit|polkit|exe,dev,doc,nls
yes|poppler|poppler,poppler-glib,lcms2|exe,dev,doc,nls
yes|popt|popt|exe,dev,doc,nls
no|powerapplet_tray||exe,dev			#petbuild
yes|ppp|ppp|exe,dev>null,doc,nls
yes|precord||exe
yes|prename||exe
yes|procps-ng|procps-ng|exe
no|psip||exe,dev
yes|PupClockset||exe
yes|PupControl||exe
yes|Pup-Kview||exe
yes|pupmd5sum||exe
yes|PupMenu||exe
yes|Pup-SysInfo||exe
no|pure-ftpd||exe,dev
yes|pwsget||exe
yes|python2|python|exe>dev,dev,doc,nls
yes|qpdf|qpdf|exe,dev,doc,nls| #needed for cups
yes|rdesktop|rdesktop,libsamplerate,pcsclite|exe,dev,doc,nls
yes|readline|readline|exe,dev,doc,nls
no|regionset||exe,dev,doc,nls				# txz
no|retrovol||exe,dev,doc,nls
no|rox-filer||exe,dev,doc,nls
yes|rp-pppoe|rp-pppoe|exe,dev
yes|rsync|rsync,xxhash|exe,dev,doc,nls
no|rtmpdump||exe,dev,doc,nls
no|rubix||exe,dev
no|ruby|ruby|exe>dev,dev,doc,nls
yes|rxvt-unicode|rxvt-unicode|exe,dev>null,doc,nls
no|samba||exe,dev,doc
no|sane-backends||exe,dev,doc,nls
yes|SaveFolderBackup||exe
no|schroedinger||exe,dev,doc,nls
yes|sdl|sdl12-compat,sndio|exe,dev,doc,nls
yes|sed|sed|exe,dev>null,doc,nls
yes|serf|serf|exe>dev,dev,doc,nls
yes|shadow|shadow|exe,dev,doc,nls
yes|shared-mime-info|shared-mime-info|exe,dev,doc,nls
no|simple-mtpfs||exe,dev,doc,nls 			#pupmtp
yes|snap2||exe
yes|speex|speex|exe,dev,doc
yes|sqlite|sqlite|exe,dev,doc,nls
yes|squashfs-tools|squashfs-tools|exe,dev
yes|startup-notification|startup-notification|exe,dev,doc,nls
yes|strace|strace|exe>dev,dev,doc,nls
no|streamripper||exe,dev,doc,nls
no|subversion|subversion|exe>dev,dev,doc,nls
no|sudoku_slitaz||exe
yes|sudo|sudo|exe,dev,doc,nls
no|svgalib|svgalib|exe,dev,doc
no|switch2||exe,dev,doc
no|sylpheed||exe,doc>exe,dev,nls>null
yes|sysfsutils|sysfsutils|exe,dev,doc,nls
yes|sys-info||exe
yes|syslinux|syslinux|exe,dev>null,doc,nls
no|sysvinit||exe,dev
yes|talloc|talloc|exe,dev,doc,nls
yes|tar|tar|exe,dev>null,doc,nls
yes|tas||exe,nls
yes|tcl|tcl,tk|exe>dev,dev,doc,nls
yes|tcpdump|tcpdump|exe,dev,doc,nls
yes|tevent|tevent|exe,dev,doc,nls
yes|texinfo|texinfo|exe>dev,dev,doc,nls
yes|tiff|libtiff|exe,dev,doc,nls
yes|tinyxml2|tinyxml2|exe,dev,doc,nls
no|transmission||exe,dev,doc,nls
no|trousers||exe,dev,doc,nls
yes|usb-modeswitch-data||exe,dev|pet:noarch
yes|usb-modeswitch|usb_modeswitch|exe,dev
yes|usbutils|usbutils|exe,dev,doc,nls
yes|util-linux|util-linux,util-linux-libs|exe,dev,doc,nls
no|util-macros|xorg-util-macros|exe>dev,dev,doc,nls
no|v4l-utils||exe,dev,doc,nls						# REVERTED due Qt5 depend 160220
yes|vala|vala|exe,dev,doc,nls
yes|vamps|vamps|exe,dev,doc,nls
yes|viewnior|viewnior|exe,dev,doc,nls
no|vobcopy||exe,dev,doc,nls
no|vte2|vte290|exe,dev,doc,nls
yes|vte3|vte3|exe,dev,doc,nls
yes|vulkan-loader|vulkan-icd-loader|exe,dev,doc,nls
yes|wayland|wayland|exe,dev,doc,nls		# added to current 200220 for mesa
yes|wcpufreq||exe
yes|wget|wget|exe,dev>null,doc,nls
yes|wireless_tools|wireless_tools|exe,dev,doc
yes|wpa_supplicant|wpa_supplicant|exe,dev>null,doc,nls
yes|wvdial|wvdial|exe,dev,doc,nls
yes|wv|wv|exe,dev,doc,nls
yes|wvstreams|wvstreams|exe,dev,doc,nls
yes|xorgproto|xorgproto,xcb-proto|exe>dev,dev,doc,nls
yes|x264|x264|exe,dev
yes|x265|x265|exe,dev
no|xarchive||exe,doc>exe,dev>null,nls
no|xbps||exe,dev,doc,nls
yes|xcb-util-keysyms|xcb-util-keysyms|exe,dev,doc,nls
yes|xcb-util|xcb-util|exe,dev,doc,nls
yes|xclip|xclip|exe,dev,doc,nls
yes|xcur2png|xcur2png|exe,dev,doc							# .txz
no|xdelta||exe,dev
no|xdg_puppy_jwm||exe						# petbuild
no|Xdialog||exe,dev,doc,nls
yes|xf86-video-fbdev|xf86-video-fbdev|exe,dev,doc|
no|xfdiff||exe,dev,nls
no|xinvaders3d||exe,dev
no|x-keyboard||exe,dev
no|xlock_gui||exe
no|xlockmore||exe,dev          # petbuild
yes|xorg_base_new|xorg-appres,xorg-bdftopcf,xbitmaps,fontconfig,xorg-fonttosfnt,xorg-iceauth,libfontenc,libice,libsm,libx11,libxau,libxaw,libxcomposite,libxcursor,libxdamage,libxdmcp,libxext,libxfixes,libxft,libxi,libxinerama,libxkbfile,libxmu,libxpm,libxpresent,libxrandr,libxrender,libxres,libxss,libxt,libxtst,libxv,libxvmc,libxxf86vm,libxcvt,xorg-mkfontscale,mtdev,xorg-sessreg,xorg-setxkbmap,xorg-smproxy,xorg-x11perf,xorg-xauth,xorg-xbacklight,xorg-xbiff,xorg-xclipboard,xorg-xclock,xorg-xconsole,xorg-xcursorgen,xorg-xdpyinfo,xorg-xdriinfo,xorg-xev,xorg-xfontsel,xorg-xgamma,xorg-xhost,xorg-xinit,xorg-xkbcomp,xorg-xkbutils,xorg-xkill,xorg-xload,xorg-xmag,xorg-xmessage,xorg-xmodmap,xorg-xprop,xorg-xrandr,xorg-xrdb,xorg-xrefresh,xorg-xset,xorg-xsetroot,xorg-xvidtune,xorg-xvinfo,xorg-xwd,xorg-xwininfo,libdrm,xorg-xinput,xkeyboard-config|exe,dev,doc,nls
no|xorg_base_new|xorg-appres,xorg-bdftopcf,xbitmaps,evieext,fontconfig,xorg-fonttosfnt,fslsfonts,fstobdf,xorg-iceauth,libfontenc,libFS,libice,libsm,libx11,libxau,libxaw,libxcomposite,libxcursor,libxdamage,libxdmcp,libXevie,libxext,libxfixes,libXfont,libXfontcache,libxft,libxi,libxinerama,libxkbfile,libxmu,libxpm,libxpresent,libxrandr,libxrender,libxres,libxss,libxt,libxtst,libxv,libxvmc,libXxf86dga,libXxf86misc,libxxf86vm,luit,mkcomposecache,xorg-mkfontscale,mtdev,rendercheck,xorg-sessreg,xorg-setxkbmap,showfont,xorg-smproxy,xorg-x11perf,xorg-xauth,xorg-xbacklight,xorg-xbiff,xorg-xclipboard,xorg-xclock,xorg-xconsole,xorg-xcursorgen,xorg-xdpyinfo,xorg-xdriinfo,xorg-xev,xf86dga,xorg-xfontsel,xorg-xgamma,xorg-xhost,xorg-xinit,xorg-xkbcomp,xorg-xkbutils,xorg-xkill,xorg-xload,xorg-xmag,xorg-xmessage,xorg-xmodmap,xorg-xprop,xorg-xrandr,xorg-xrdb,xorg-xrefresh,xorg-xset,xorg-xsetroot,xstdcmap,xorg-xvidtune,xorg-xvinfo,xorg-xwd,xorg-xwininfo,libdrm,xorg-xinput,xkeyboard-config|exe,dev,doc,nls
no|xorg-cf-files||exe>dev,dev,doc,nls
no|xsane||exe,dev>null,doc,nls
yes|xserver_xorg|xorg-server,xf86-video-*,xf86-input-*,-xf86-input-evdev,-xf86-input-synaptics,libinput,libwacom,lua54|exe,dev,doc,nls
no|xsoldier||exe,dev,doc
yes|xtrans|xtrans|exe>dev,dev,doc,nls
yes|xvidcore|xvidcore|exe,dev
no|xvkbd||exe,dev
yes|xwd|xorg-xwd|exe,dev,doc,nls
yes|xz|xz|exe,dev,doc,nls
no|yad|yad|exe,dev,doc,nls    # petbuild
no|yahtzeez||exe
yes|yasm|yasm|exe>dev,dev,doc,nls
yes|YASSM||exe
no|zarfy||exe,dev
yes|zip|zip|exe,dev>null,doc,nls
yes|zlib|zlib|exe,dev,doc,nls
yes|zstd|zstd|exe,dev,doc,nls

# for other fixes see _00build.conf extra commands
no|z_hwdata|hwdata|exe						# .pet
no|fontconfig_config||exe,dev,doc			# .deb
no|apulse||exe								# .pet from .debian
no|mplayer_libcdio16_fix||exe				# libcdio-16
no|openssl10-solibs|openssl10-solibs|exe	# fix for sylpheed-3.5.1

yes|lxrandr|lxrandr|exe,dev,doc,nls			# ponce
yes|lxtask|lxtask|exe,dev,doc,nls			# ponce
yes|lxterminal|lxterminal|exe,dev,doc,nls	# ponce
yes|patch|patch|exe,dev,doc,nls				# current
no|lx_gtk3_prep||exe						# .pet

no|00_vpup64_fix||exe
no|00_vpup64_glibc_symlinks||exe
no|samba_simple_setup||exe
no|z_void_rightclicks||exe

yes|devxcomps|libuv,rhash,jsoncpp,libelf,sdl12-compat,acl,alsa-lib,apr,apr-util,aspell,at-spi2-core,atkmm,attr,audiofile,avahi,bash,binutils,boost,brotli,bzip2,c-ares,cairo,cairomm,cracklib,cups,dbus,dbus-glib,dconf,device-mapper,e2fsprogs,elfutils,systemd-libs,exiv2,expat,file,fontconfig,freetype2,fribidi,fuse2,gc,gdbm,gdk-pixbuf2,geany,gettext,ghostscript,giflib,glade,glew,glib2,glibc,glibmm,glu,gmp,gnutls,graphite,gtk3,gtkmm3,guile,gutenprint,harfbuzz,icu,inotify-tools,iptables,libisl,jansson,jasper,json-glib,judy,keyutils,lcms2,libice,libsm,libxcrypt,libx11,libxss,libxau,libxaw,libxcomposite,libxcursor,libxdamage,libxdmcp,libxext,libxfixes,libxfont2,libxft,libxi,libxinerama,libxmu,libxpm,libxpresent,libxrandr,libxrender,libxres,libxt,libxtst,libxv,libxvmc,libxxf86vm,libaio,libao,libarchive,libatomic,util-linux-libs,libcap,libcap-ng,libcddb,libcdio,libcdio-paranoia,libconfig,libcupsfilters,curl,libdaemon,libdatrie,libdrm,libdvdcss,libdvdnav,libdvdread,libedit,libepoxy,libev,libevdev,libevent,libexif,libffi,flac,libfontenc,mesa,libgcc,libgcrypt,libglvnd,libgpg-error,libgsf,libgudev,libical,libid3tag,libidn,libidn2,libieee1284,libinput,libjpeg-turbo,kmod,libldap,ldns,libtool,lz4,xz,libmad,libmng,libmnl,libmpc,libmtp,libnetfilter_conntrack,netpbm,libnfnetlink,libnftnl,libnl,libnotify,libnsl,libogg,openjpeg2,parted,libpcap,libpciaccess,libpng,libpsl,libpwquality,qpdf,libquadmath,libraw1394,librsvg,libsamplerate,libsasl,libwebp,libsigc++,libsigsegv,libsndfile,libsoup3,libssh,libssh2,libstdc++,sysfsutils,libtasn1,libthai,libtheora,libtirpc,libunistring,libunwind,liburing,libusb,libusb-compat,libutf8proc,libvorbis,libvpx,libwacom,libx86,libxcvt,libxcb,libxkbcommon,libxkbfile,libxml2,libxshmfence,libxslt,libyaml,zstd,lua54,lzlib,lzo,mpfr,mtdev,ncurses,nettle,libnghttp2,nspr,nss,ntfs-3g,openssl,opus,orc,p11-kit,pam,pango,pangomm,pciutils,pcre,pcre2,pixman,polkit,poppler,popt,ppp,procps-ng,python,readline,serf,sqlite,startup-notification,tcl,libtiff,tinyxml2,tk,unbound,vala,vte3,wayland,x264,x265,xcb-util,xcb-util-keysyms,xf86-input-libinput,xf86-input-wacom,xorg-server-devel,xxhash,zlib|exe>dev,dev,doc,nls
yes|kernel-libc-headers|linux-api-headers|exe>dev,dev,doc,nls
no|00_vpup64devel_fix||exe>dev,dev
'
SPECSEOF

# ---------- PET repos + build config (based on the GTK3 trixie64 pup) ----------
cp -f $TRIXIE/DISTRO_PET_REPOS $T/
cp -rf $TRIXIE/support/gcc14_permissive $T/support/
cp -f $TRIXIE/_00build.conf $T/_00build.conf
[ -f $TRIXIE/_00build_2.conf ] && cp -f $TRIXIE/_00build_2.conf $T/
sed -i \
  -e 's/^FDRV_INC=.*/FDRV_INC=""/' \
  -e '/^PETBUILDS=.*labwc-puppy/d' \
  -e '/gdebi/d' -e '/exec synaptic/d' \
  -e '/sfwbar/d' -e '/network-idle-symbolic\|network-offline-symbolic/d' \
  -e 's/Packages-debian-\*/Packages-arch-*/' \
  $T/_00build.conf
# Puppy apps that Void took as PETs: build them from source instead
sed -i '/^PETBUILD_GTK=/i PETBUILDS="$PETBUILDS rox-filer freememapplet netmon_wce powerapplet_tray firewallstatus"' $T/_00build.conf
grep -q '^PETBUILDS=.*viewnior' $T/_00build.conf || \
  sed -i '/^PETBUILD_GTK=/i PETBUILDS="$PETBUILDS viewnior spacefm lxterminal epdfview"' $T/_00build.conf

# ---------- patch woof-code ----------
# 0setup: convert Arch dbs
grep -q 'support/arch/arch0setup' woof-code/0setup || \
  sed -i 's%^  void)$%  arch)\n\tsupport/arch/arch0setup ${ONE_PKGLISTS_COMPAT}\n   ;;\n  void)%' woof-code/0setup
# 2createpackages: drop pacman metadata files from extracted packages
grep -q '.PKGINFO' woof-code/2createpackages || \
  sed -i 's%^\(\t\ttar --directory=${TARGET_DIR}/ -xf ${ONEBINARYPKG}\)$%\1\n\t\trm -f ${TARGET_DIR}/.PKGINFO ${TARGET_DIR}/.MTREE ${TARGET_DIR}/.BUILDINFO ${TARGET_DIR}/.INSTALL ${TARGET_DIR}/.CHANGELOG%' woof-code/2createpackages
# 3builddistro: run ldconfig for arch like void
sed -i 's%^\(\t*\)\[ "$DISTRO_BINARY_COMPAT" = "void" \] && \[ $CROSSBUILD -eq 0 -o -n "$QEMU" \] && chroot%\1[ "$DISTRO_BINARY_COMPAT" = "void" -o "$DISTRO_BINARY_COMPAT" = "arch" ] \&\& [ $CROSSBUILD -eq 0 -o -n "$QEMU" ] \&\& chroot%' woof-code/3builddistro

# ---------- GitHub Actions workflow ----------
mkdir -p .github/workflows
cat > .github/workflows/arch-archpup.yml <<'EOF'
name: arch-archpup

on:
  workflow_dispatch:

jobs:
  build:
    uses: ./.github/workflows/build.yml
    with:
      repo: ${{ github.repository }}
      ref: ${{ github.ref }}
      runner: ubuntu-24.04
      arch: x86_64
      compat-distro: arch
      compat-distro-version: archpup64
      kernel: 6.18.x
      artifact: arch-archpup64-${{ github.run_number }}
      retention: 16
EOF

echo "== Checks =="
grep -n 'arch0setup' woof-code/0setup
grep -n 'PKGINFO' woof-code/2createpackages
grep -n '"arch" \]' woof-code/3builddistro
echo "Done. Commit and run the 'arch-archpup' workflow from the Actions tab."
