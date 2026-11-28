# project.janet - Dot's dependencies, for jpm
#
# This file is part of Dot.
#
# Dot is free software; you are free to copy and/or modify it under the
# terms of the GNU General Public License (GPL) as published by the Free
# Software Foundation - version 3 or, at your option, any later version.
#
# Dot is distributed in the hope that it will be useful, but without any
# warranty; without even the implied warranty of merchantability or
# fitness for a particular purpose. See the file COPYING for further
# details.

# Dot's dependencies, for jpm: run `jpm deps` in this folder to install
# them. (janet-braille, for .janet translation tables, is optional and
# installed from its own folder.)
(declare-project
  :name "dot"
  :description "A braille notetaking environment."
  :license "GPL-3.0-or-later"
  :dependencies ["spork"])
