{ pkgs, ... }:

let
  ciscoPacketTracer901 =
    let
      version = "9.0.1";
      appimage = pkgs.stdenvNoCC.mkDerivation {
        pname = "cisco-packet-tracer-appimage";
        inherit version;

        src = pkgs.requireFile {
          name = "CiscoPacketTracer_901_Ubuntu_64bit.deb";
          sha256 = "16s7b4a9qwh8filpr7k47r4jzlclwnkc2dcsmrr5723rwy3xv0rn";
          url = "https://www.netacad.com/resources/lab-downloads";
        };

        nativeBuildInputs = [ pkgs.dpkg ];

        installPhase = ''
          runHook preInstall
          cp opt/pt/packettracer.AppImage $out
          runHook postInstall
        '';
      };
    in
    pkgs.appimageTools.wrapType2 rec {
      pname = "cisco-packet-tracer";
      inherit version;
      src = appimage;

      extraPkgs = _: with pkgs; [
        libpng
        libxkbfile
      ];

      extraBwrapArgs = [
        "--setenv QT_QPA_PLATFORM xcb"
      ];

      extraInstallCommands =
        let
          contents = pkgs.appimageTools.extract { inherit pname version src; };
        in
        ''
          mv $out/bin/${pname} $out/bin/packettracer9

          install -Dm444 ${contents}/CiscoPacketTracer-*.desktop $out/share/applications/cisco-packet-tracer-9.desktop
          if [ -f ${contents}/CiscoPacketTracerPtsa-*.desktop ]; then
            install -Dm444 ${contents}/CiscoPacketTracerPtsa-*.desktop $out/share/applications/cisco-packet-tracer-ptsa-9.desktop
          fi

          substituteInPlace $out/share/applications/*.desktop \
            --replace-fail "Exec=@EXEC_PATH@" "Exec=packettracer9" \
            --replace-fail "Icon=app" "Icon=cisco-packet-tracer-9"

          install -Dm444 ${contents}/usr/share/icons/hicolor/48x48/apps/app.png $out/share/icons/hicolor/48x48/apps/cisco-packet-tracer-9.png
          cp -r ${contents}/usr/share/icons/gnome/48x48/mimetypes $out/share/icons/hicolor/48x48/

          for desktop in $out/share/applications/*.desktop; do
            sed -i '/^\[Desktop Entry\]/a StartupWMClass=PacketTracer' "$desktop"
          done
        '';
    };
in
{
  home.packages = with pkgs; [
    # CCNA Simulation & XWayland bridge for Niri
    ciscoPacketTracer901
    xwayland-satellite

    # Network troubleshooting CLI
    tcpdump
    mtr
    dnsutils
    sipcalc
    nmap
    iperf3
  ];
}
