import Quickshell
import "layouts" as Layouts
import "features/launcher" as Launcher
import "features/system-metrics" as Metrics
import "features/workspaces" as Workspaces
import "features/audio" as Audio
import "features/microphone" as Microphone
import "features/idle" as Idle
import "features/transcription" as Transcription
import "features/dictation" as Dictation
import "features/network" as Network
import "features/bluetooth" as Bluetooth
import "features/battery" as Battery
import "features/clock" as Clock
import "features/lock" as Lock
import "features/questions" as Questions
import "features/vanta" as Vanta
import "features/walking-pad" as WalkingPad
import "features/wallpaper" as Wallpaper

ShellRoot {
  Launcher.State { id: launcher }
  Launcher.Apps { id: launcherApps }
  Launcher.Bookmarks { id: launcherBookmarks }
  Launcher.Calculator { id: launcherCalculator }
  Launcher.Clipboard { id: launcherClipboard }
  Launcher.Emoji { id: launcherEmoji }
  Metrics.State { id: metrics }
  Workspaces.State { id: workspaces }
  Audio.State { id: audio }
  Microphone.State { id: microphone }
  Idle.State { id: idle }
  Transcription.State { id: transcription }
  Dictation.State { id: dictation }
  Network.NetworkState { id: network }
  Bluetooth.State { id: bluetooth }
  Battery.State { id: battery }
  Clock.State { id: clock }
  Lock.State { id: lock }
  Questions.State { id: questions }
  Vanta.State { id: vanta }
  WalkingPad.State { id: walkingPad }
  Wallpaper.State { id: wallpaper }
  Layouts.Wallpaper { featureState: wallpaper }
  Layouts.Questions { featureState: questions }
  Layouts.ColorPicker {}
  Layouts.Launcher {
    session: Launcher.Session {
      modes: ({
        apps: launcherApps,
        bookmarks: launcherBookmarks,
        calculator: launcherCalculator,
        clipboard: launcherClipboard,
        emoji: launcherEmoji
      })
    }
  }

  Variants {
    model: Quickshell.screens

    Layouts.Bar {
      required property var modelData
      screen: modelData
      launcherState: launcher
      metricsState: metrics
      workspacesState: workspaces
      audioState: audio
      microphoneState: microphone
      idleState: idle
      transcriptionState: transcription
      dictationState: dictation
      networkState: network
      bluetoothState: bluetooth
      batteryState: battery
      clockState: clock
      lockState: lock
      vantaState: vanta
      walkingPadState: walkingPad
    }
  }
}
