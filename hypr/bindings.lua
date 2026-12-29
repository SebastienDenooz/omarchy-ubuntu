-- Personal bindings and layout fixes (omarchy-ubuntu kit).
-- Omarchy's own bindings stay active (see "omarchy menu keybindings" / SUPER + K).
-- To drop them all: omarchy_default_bindings = false in hyprland.lua before require("default.hypr.omarchy").

-- === AZERTY =======================================================================
-- Nothing to add: Omarchy 4.6 binds by keycode what AZERTY cannot type without Shift or AltGr. The Quake
-- console is on the key left of 1 (SUPER + code:49, the ² key; the scratchpad is on SUPER + S), monitor
-- scaling on the :/ key (code:61), transcode on the ;. key (code:60). Omarchy reads the layout from
-- /etc/vconsole.conf, which Ubuntu links to /etc/default/keyboard (tmpfiles.d/debian.conf).
--
-- Do not bind one of those keys again with o.bind: Hyprland runs every bind of a key. Up to Omarchy 4.5 this
-- file put the scratchpad on code:49; with 4.6 that opened an empty scratchpad over the console.
-- o.rebind replaces the bind a key already has.

-- === Alt+Tab ======================================================================
-- Omarchy's behaviour is kept: ALT + Tab and ALT + SHIFT + Tab cycle the windows of the active
-- workspace, SUPER + ALT + Tab cycles within a group, CTRL + ALT + Tab switches monitors.

-- === Dictation (Voxtype) ==========================================================
-- Omarchy binds ALT + SPACE (toggle) and ALT + Alt_R (hold) once a dictation backend is set
-- (~/.config/omarchy/defaults/dictation = voxtype). Keep the 4.0 keys too: hold F9 to talk,
-- SUPER + CTRL + X to toggle (a rebind: 4.6 gives that key to the agents panel).
if o.dictation_installed() then
  o.bind_hold("F9", "Start dictation (push-to-talk)", "omarchy-dictation start", "Stop dictation (push-to-talk)", "omarchy-dictation stop")
  o.rebind("SUPER + CTRL + X", "Toggle dictation", "omarchy-dictation toggle")
end

-- === Customization examples =======================================================
-- o.rebind("SUPER + SHIFT + O", "Joplin", "joplin-desktop")          -- replace a default
-- hl.unbind("SUPER + SHIFT + E")                                     -- remove a default (HEY Email)
-- o.bind("SUPER + SHIFT + Z", "Zed", { launch = "zed" })             -- add an application
