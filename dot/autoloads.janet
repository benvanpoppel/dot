# Apps that load when first used. Each needs outside programs and many
# sessions never touch them, so only what they provide is said here;
# the first use loads the module itself. See autoload in modes.janet.

(import ./commands :prefix "")

(autoload "fiction"
  :commands {:fiction/play "Play an interactive fiction story."
             :fiction/stories "List your stories; return plays one."}
  :modes {:fiction [".z1" ".z2" ".z3" ".z4" ".z5" ".z6" ".z7" ".z8" ".zblorb" ".zlb"
                    ".ulx" ".gblorb" ".glb" ".blorb" ".blb"]}
  :applications {"games" :fiction/stories})

(autoload "mail"
  :commands {:mail/open "Read and write mail."
             :mail/compose "Write a new message."
             :mail/sync "Sync mail with the server now."}
  :modes {:mail-compose [".draft"]}
  :applications {"mail" :mail/open})

(bind (letter "134") :mail/open (get (global-keymap (chord "124")) (letter "134")))   # spc+f m m
