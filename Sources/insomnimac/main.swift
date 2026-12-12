import Dispatch
import InsomnimacCore

let listener = TailnetListener(
    sleepHold: SleepHold(limit: 8 * 60 * 60),
    port: 8463,
    bindAddress: TailnetListener.tailscaleAddress
)
listener.start()
dispatchMain()
