# launcher/embed.awk - Janet source files as C strings, for the dot
# command to carry: awk -f launcher/embed.awk vendor/spork/*.janet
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

# Each file becomes {"folder/name", "text"}, named as Janet imports it:
# vendor/spork/path.janet is "spork/path". A ? is escaped too, so that
# no ?? in the text is read as a trigraph.

BEGIN {
    print "/* Made by launcher/embed.awk from the files named; not to be edited. */"
    print "static const struct { const char *name; const char *text; } embedded[] = {"
}

FNR == 1 {
    if (NR > 1) print "    },"
    count = split(FILENAME, parts, "/")
    name = parts[count]
    sub(/\.janet$/, "", name)
    if (count > 1) name = parts[count - 1] "/" name
    printf "    {\"%s\",\n", name
}

{
    gsub(/\\/, "\\\\")
    gsub(/"/, "\\\"")
    gsub(/\?/, "\\?")
    gsub(/\t/, "\\t")
    printf "     \"%s\\n\"\n", $0
}

END {
    if (NR > 0) print "    },"
    print "    {0, 0}"
    print "};"
}
