# Desktop client for UniFi Teleport
# my.services.wifiman starts the daemon
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  copyDesktopItems,
  dpkg,
  makeDesktopItem,
  wrapGAppsHook3,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  glib-networking,
  gtk3,
  libsoup_3,
  webkitgtk_4_1,
  libayatana-appindicator,
  gawk,
  iw,
  xdg-utils,
}:
let
  # the app runs `iw phy | awk` and asks xdg-mime who handles its links
  appPath = lib.makeBinPath [
    gawk
    iw
    xdg-utils
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "wifiman-desktop";
  version = "1.3.0";

  src = fetchurl {
    url = "https://desktop.wifiman.com/wifiman-desktop-${finalAttrs.version}-amd64.deb";
    hash = "sha256-K7dbc8CS5DWSu9QIQWKPIiAAvqlaKDiar+hK2vJ5zXg=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    dpkg
    wrapGAppsHook3
  ];

  buildInputs = [
    cairo
    dbus
    gdk-pixbuf
    glib
    glib-networking # TLS in the web view
    gtk3
    libsoup_3
    webkitgtk_4_1
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb --fsys-tarfile "$src" | tar --extract
    runHook postUnpack
  '';

  # binary keeps its name under libexec/ (a wrapper in bin/ would
  # rename it): the app derives the name of its link handler from it
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib"
    cp -r usr/share "$out/share"
    cp -r usr/lib/wifiman-desktop "$out/lib/"
    # no executable bit in the .deb, so patchShebangs would skip it
    chmod +x "$out/lib/wifiman-desktop/wg_report.sh"
    install -Dm755 usr/bin/wifiman-desktop "$out/libexec/wifiman-desktop"
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "wifiman-desktop-handler";
      desktopName = "WiFiman Desktop";
      exec = "wifiman-desktop %u";
      icon = "wifiman-desktop";
      noDisplay = true;
      mimeTypes = [ "x-scheme-handler/wifiman-desktop-dl" ];
    })
  ];

  dontAutoPatchelf = true;
  dontWrapGApps = true;
  dontStrip = true; # prebuilt
  postFixup = ''
    autoPatchelf -- "$out"
    patchelf \
      --add-rpath ${lib.makeLibraryPath [ libayatana-appindicator ]} \
      "$out/libexec/wifiman-desktop"
    makeWrapper "$out/libexec/wifiman-desktop" "$out/bin/wifiman-desktop" \
      "''${gappsWrapperArgs[@]}" \
      --prefix PATH : ${appPath}
  '';

  meta = {
    description = "Ubiquiti WiFiman Desktop, the client for UniFi Teleport";
    homepage = "https://ui.com/download/app/wifiman-desktop";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "wifiman-desktop";
  };
})
