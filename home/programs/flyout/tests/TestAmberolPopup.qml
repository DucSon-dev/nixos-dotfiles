import QtQuick
import "../core" as Core

// Headless test harness verifying Amberol MPRIS auto-popup transitions,
// auto-dismiss timeout (3500ms scaled for test), hover suspension, and pin precedence.
QtObject {
    id: root

    property Core.StateMachine fsm: Core.StateMachine {
        id: stateMachine
        autoHideInterval: 80 // scaled for deterministic headless testing
    }

    property Core.MprisBridge bridge: Core.MprisBridge {
        id: mprisBridge
        stateMachine: root.fsm
    }

    property int step: 0

    function assert(condition, message) {
        if (!condition) {
            console.error("ASSERTION FAILED: " + message);
            Qt.exit(1);
        }
    }

    // Timer simulating the lifecycle of an Amberol playback session
    property Timer runner: Timer {
        interval: 20
        repeat: true
        running: true
        onTriggered: {
            root.step++;

            switch (root.step) {
            case 1:
                console.log("[TEST CASE 1] Initial Launch -> Amberol idle -> Capsule visible, Popup hidden");
                assert(fsm.currentState === fsm.stateIdle, "FSM must start in stateIdle (0)");
                assert(fsm.isExpanded === false, "Flyout must not be expanded initially");
                assert(bridge.hasMedia === false, "Bridge hasMedia must initially be false");
                break;

            case 2:
                console.log("[TEST CASE 2] Amberol starts playback -> MPRIS emits Playing -> FSM transitions to AUTO_POPPED");
                // Simulate Amberol line feed: io.bassi.Amberol Playing Track 1
                bridge.parseMetadata("io.bassi.Amberol|||Amberol Symphony No. 1|||Ludwig van Beethoven|||Immortal Classical|||file:///tmp/art1.png|||Playing|||1000000|||180000000|||true|||false|||None|||false");
                assert(bridge.activePlayer === "io.bassi.Amberol", "Active player must be io.bassi.Amberol");
                assert(bridge.hasMedia === true, "Bridge hasMedia must be true");
                assert(bridge.isPlaying === true, "Bridge isPlaying must be true");
                assert(fsm.currentState === fsm.stateAutoPopped, "FSM must transition to stateAutoPopped (1)");
                assert(fsm.isExpanded === true, "Popup must be expanded in stateAutoPopped");
                assert(fsm._autoHideTimer.running === true, "Auto-dismiss timer must be running");
                break;

            case 3:
                console.log("[TEST CASE 3] Track change while playing -> FSM resets auto-dismiss timer -> Popup stays visible");
                // Amberol track transition to Track 2
                bridge.parseMetadata("io.bassi.Amberol|||Amberol Symphony No. 2|||Ludwig van Beethoven|||Immortal Classical|||file:///tmp/art2.png|||Playing|||500000|||200000000|||true|||true|||None|||false");
                assert(bridge.title === "Amberol Symphony No. 2", "Title must update to Track 2");
                assert(fsm.currentState === fsm.stateAutoPopped, "FSM must remain in stateAutoPopped");
                assert(fsm._autoHideTimer.running === true, "Timer must be reset and active");
                break;

            case 4:
                console.log("[TEST CASE 4A] Mouse hover over popup card -> Auto-dismiss timer suspends");
                fsm.isHovered = true;
                break;

            case 10:
                // After 120ms (exceeding 80ms timer duration), hover must have prevented dismissal to stateIdle
                console.log("[TEST CASE 4B] Verifying hover suspension: still in stateAutoPopped despite elapsed time");
                assert(fsm.currentState === fsm.stateAutoPopped, "Must not dismiss while hovered");
                console.log("[TEST CASE 4C] Mouse leaves hover -> Timer resumes and dismisses to IDLE");
                fsm.isHovered = false;
                break;

            case 16:
                // After un-hovering and another 120ms, timer expires
                assert(fsm.currentState === fsm.stateIdle, "FSM must dismiss to stateIdle after hover is released");
                assert(fsm.isExpanded === false, "Popup must be hidden");
                break;

            case 17:
                console.log("[TEST CASE 5] Manual toggle / Pin priority -> Capsule clicked, pin overrides auto-dismiss");
                fsm.togglePin();
                assert(fsm.currentState === fsm.statePinned, "FSM must transition to statePinned (2)");
                assert(fsm._autoHideTimer.running === false, "Auto-hide timer must be stopped when pinned");

                // Trigger another Amberol track change while pinned
                bridge.parseMetadata("io.bassi.Amberol|||Amberol Overture|||Ludwig van Beethoven|||Immortal Classical|||file:///tmp/art3.png|||Playing|||0|||210000000|||true|||true|||None|||false");
                assert(fsm.currentState === fsm.statePinned, "Pin state must take precedence over track transition autoPop");
                assert(fsm.isExpanded === true, "Flyout remains expanded");

                // Unpin back to idle
                fsm.togglePin();
                assert(fsm.currentState === fsm.stateIdle, "Toggling pin again returns to stateIdle");
                break;

            case 18:
                console.log("=================================================");
                console.log("ALL 5 AMBEROL AUTO-POPUP TEST CASES PASSED (100%)");
                console.log("=================================================");
                runner.running = false;
                Qt.exit(0);
                break;
            }
        }
    }
}
