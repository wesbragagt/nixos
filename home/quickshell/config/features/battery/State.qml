import QtQuick
import "../../shared" as Shared

Item {
  id: state
  property bool pollingEnabled: true
  property var statusRunner: Shared.CommandRunner {}
  property var profileRunner: Shared.CommandRunner {}
  property string profile: ""
  property var profileChoices: []
  property string profileError: ""
  property bool writingProfile: false
  readonly property bool profileBusy: profileRunner.busy
  readonly property string profilePath: "/sys/firmware/acpi/platform_profile"
  property int capacity: -1
  property string status: ""
  property int remainingMinutes: -1
  property real watts: NaN
  readonly property string remainingTime: remainingMinutes < 0 ? "" : remainingMinutes >= 60 ? Math.floor(remainingMinutes / 60) + "h " + (remainingMinutes % 60) + "m" : remainingMinutes + "m"
  readonly property string tooltipText: status + (remainingTime ? "\nAbout " + remainingTime + (charging ? " until full" : " remaining") : "")
  readonly property bool available: capacity >= 0
  readonly property bool charging: status === "Charging"

  function refresh() {
    return statusRunner.start(["sh", "-c", 'for battery in /sys/class/power_supply/*; do [ "$(cat "$battery/type" 2>/dev/null)" = Battery ] || continue; [ "$(cat "$battery/present" 2>/dev/null)" = 0 ] && continue; cat "$battery/uevent"; break; done'])
  }

  function refreshProfile() {
    return profileRunner.start(["cat", profilePath, profilePath + "_choices"])
  }

  function selectProfile(choice) {
    if (choice === profile || !profileChoices.includes(choice) || profileBusy) return
    profileError = ""
    writingProfile = true
    if (!profileRunner.start(["sudo", "-n", "tee", profilePath], choice + "\n")) writingProfile = false
  }

  Connections {
    target: state.profileRunner
    function onCompleted(result) {
      if (state.writingProfile) {
        state.writingProfile = false
        if (result.exitCode !== 0) state.profileError = "Could not change the firmware profile."
        state.refreshProfile()
        return
      }
      const lines = result.stdout.trim().split("\n")
      state.profile = result.exitCode === 0 && lines.length === 2 ? lines[0].trim() : ""
      state.profileChoices = state.profile ? lines[1].trim().split(/\s+/) : []
    }
  }

  Connections {
    target: state.statusRunner
    function onCompleted(result) {
      const capacity = result.stdout.match(/^POWER_SUPPLY_CAPACITY=(\d+)$/m)
      const status = result.stdout.match(/^POWER_SUPPLY_STATUS=(.+)$/m)
      state.capacity = result.exitCode === 0 && capacity && Number(capacity[1]) <= 100 ? Number(capacity[1]) : -1
      state.status = status ? status[1] : ""
      function reading(name) {
        const match = result.stdout.match(new RegExp("^POWER_SUPPLY_" + name + "=(\\d+)$", "m"))
        return match ? Number(match[1]) : NaN
      }
      const energy = reading("ENERGY_NOW")
      const power = reading("POWER_NOW")
      const energyFull = reading("ENERGY_FULL")
      const charge = reading("CHARGE_NOW")
      const current = reading("CURRENT_NOW")
      const voltage = reading("VOLTAGE_NOW")
      state.watts = !state.available ? NaN : Number.isFinite(power) ? power / 1e6 : current * voltage / 1e12
      const chargeFull = reading("CHARGE_FULL")
      const energyLeft = state.charging ? energyFull - energy : energy
      const chargeLeft = state.charging ? chargeFull - charge : charge
      const hours = power > 0 && energyLeft >= 0 ? energyLeft / power : current > 0 && chargeLeft >= 0 ? chargeLeft / current : NaN
      state.remainingMinutes = state.available && (state.charging || state.status === "Discharging") && Number.isFinite(hours) ? Math.round(hours * 60) : -1
    }
  }
  Timer {
    interval: 30000
    running: state.pollingEnabled
    repeat: true
    onTriggered: { state.refresh(); if (state.available) state.refreshProfile() }
  }
  Component.onCompleted: if (pollingEnabled) refresh()
}
