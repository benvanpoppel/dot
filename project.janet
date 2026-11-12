# Dot's dependencies, for jpm: run `jpm deps` in this folder to install
# them. (janet-braille, for .janet translation tables, is optional and
# installed from its own folder.)
(declare-project
  :name "dot"
  :description "A braille notetaking environment."
  :dependencies ["spork"])
