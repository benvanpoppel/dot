# Everything Dot loads when it starts. A file in dot/ that isn't
# imported here (or by something that is) is lazy: found by
# index-modules and loaded when first used. Today that is mail and
# Claude. To make a module lazy, take its line out; to load one at
# startup, put it in. Apps that aren't part of Dot (interactive fiction,
# Inform) live in ~/.dot.d/autoload and load the same way.

(import ./display)
(import ./commands)
(import ./customise)
(import ./janet)
(import ./files)
(import ./archives)
(import ./document)
(import ./places)
(import ./writing)
(import ./shell)
(import ./config)
