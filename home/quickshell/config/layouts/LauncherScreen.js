function choose(screens, focusedName) {
  return screens.find(screen => screen.name === focusedName) ?? screens[0] ?? null
}
