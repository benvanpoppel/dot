# Loads the native shim and re-exports it without a prefix.
#
# Other modules use (import ./native :as n) and call n/louis-translate etc.

(import ../build/dotnative :prefix "" :export true)
