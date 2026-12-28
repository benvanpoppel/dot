# dot/apps.janet - the application menu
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

(import ./hooks)
(import ./command)
(import ./editor)
(import ./buffer)
(import ./list)
(import ./command :prefix "" :only [call-command defcommand])

# ------------------------------------------------------------------
# Applications

(def registered
  "Registered applications for the menu (spc+13478): {:name :doc :command}."
  @[])

(defn register
  "Add an application to the menu, run by command `command`."
  [name command &opt docstring]
  (def old (find-index |(= ($ :name) name) registered))
  (def entry {:name name :command command :file (dyn :current-file)
              :doc (or docstring (get-in command/defined [command :doc]) "")})
  (if old (put registered old entry) (array/push registered entry)))

(put hooks/wiring :add-application (fn [title command] (register title command)))

(defcommand menu "Choose an application to run." []
  (editor/commit-composition)
  (list/open "applications" registered
            |($ :name)
            (fn [app]
              (buffer/remove (buffer/current))
              (call-command (app :command)))))

(register "file manager" :files/open)

(register "buffer manager" :buffer/manager)

(register "janet" :help/janet)

(register "messages" :help/messages)

(register "manual" :help/manual)

(register "reference" :help/reference)
