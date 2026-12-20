pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Io
import M3Shapes
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.effects
import qs.components.images
import qs.services
import qs.utils

Item {
    id: root

    readonly property alias shape: shape

    // Remote art is fetched to a local cache file through the user's proxy instead of letting
    // QtQuick.Image hit the URL directly: the direct route to i.scdn.co is DPI-blocked (TLS
    // handshake hangs), which leaves Image.status at Image.Loading forever -> eternal spinner.
    readonly property string artUrl: Players.getArtUrl(Players.active)
    property string artSource: ""
    property string fetchingUrl: ""

    property bool hadPrevious
    property color fallbackColour: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

    function artCachePath(url: string): string {
        return `${Paths.cache}/art/${url.replace(/[^A-Za-z0-9]/g, "_")}`;
    }

    function updateArt(): void {
        artSource = "";
        fetchingUrl = artUrl;

        if (!artUrl)
            return;

        if (artUrl.startsWith("data:") || artUrl.startsWith("file:") || artUrl.startsWith("/")) {
            artSource = artUrl;
            return;
        }

        const script = 'mkdir -p "$3" || exit 1; [ -s "$2" ] && exit 0; p="${CAELESTIA_ART_PROXY:-http://127.0.0.1:2080}"; if ! curl -fsSL --connect-timeout 5 --max-time 15 --proxy "$p" "$1" -o "$2.part"; then curl -fsSL --connect-timeout 5 --max-time 15 --noproxy "*" "$1" -o "$2.part" || exit 1; fi; mv "$2.part" "$2"';

        artFetcher.exec(["sh", "-c", script, "sh", artUrl, artCachePath(artUrl), `${Paths.cache}/art`]);
    }

    onArtUrlChanged: updateArt()
    Component.onCompleted: updateArt()

    Process {
        id: artFetcher

        onExited: exitCode => {
            if (exitCode === 0 && root.artUrl && root.fetchingUrl === root.artUrl)
                root.artSource = `file://${root.artCachePath(root.artUrl)}`;
        }
    }

    // Slight glow to separate from bg
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        blurMax: 1
        shadowColor: Colours.palette.m3outline
        shadowOpacity: 0.3
    }

    Behavior on fallbackColour {
        CAnim {}
    }

    Item {
        id: shapeWrapper

        anchors.fill: parent
        layer.enabled: true
        opacity: root.fallbackColour.a

        MaterialShape {
            id: shape

            implicitSize: root.width
            shape: MaterialShape.Cookie12Sided
            color: Qt.alpha(root.fallbackColour, 1)

            Anim on rotation {
                running: true
                paused: !Players.active?.isPlaying
                from: 360
                to: 0
                duration: 23500
                easing.type: Easing.Linear
                loops: Animation.Infinite
            }
        }
    }

    MaterialIcon {
        anchors.centerIn: parent

        grade: 200
        text: image.status === Image.Error ? "broken_image" : "art_track"
        color: Colours.palette.m3onSurfaceVariant
        fontStyle: Tokens.font.icon.size((parent.width * 0.35) || 1).build()
        opacity: image.status === Image.Null || image.status === Image.Error ? 1 : 0
        animate: true

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    Loader {
        anchors.centerIn: parent
        asynchronous: true
        active: opacity > 0
        opacity: image.status === Image.Loading ? 1 : 0

        sourceComponent: LoadingIndicator {
            implicitSize: root.width * 0.3
            color: Colours.palette.m3primaryContainer
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    FadeImage {
        id: image

        anchors.fill: parent

        source: root.artSource

        layer.enabled: true
        layer.effect: Mask {
            maskSource: shapeWrapper
        }
    }
}
