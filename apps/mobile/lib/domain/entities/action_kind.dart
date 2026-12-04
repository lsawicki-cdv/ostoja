/// What a channel can be asked to do, without any wire name.
enum ActionKind {
  turnOn,
  turnOff,
  reveal,
  shut,
  stop,
  shutPartially,
  setTemperature,
  setTemperatures,
  switchToProgram,
  switchToManual,
  setLight,
  open,
  close,
  openClose,
}
