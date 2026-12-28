# dot/startup.janet - everything Dot loads when it starts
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

# Everything Dot loads when it starts. A file in dot/ that isn't
# imported here (or by something that is) is lazy: found by
# modules/index and loaded when first used. Today that is mail and
# Claude. To make a module lazy, take its line out; to load one at
# startup, put it in. Apps that aren't part of Dot (interactive fiction,
# Inform) live in ~/.dot.d/autoload and load the same way.

(import ./display)
(import ./keyboard)
(import ./commands)
(import ./customise)
(import ./janet)
(import ./repl)
(import ./language)
(import ./files)
(import ./archives)
(import ./document)
(import ./places)
(import ./writing)
(import ./shell)
(import ./config)
