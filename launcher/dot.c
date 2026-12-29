/* launcher/dot.c - the dot command: Janet, Dot's native module and
 * spork's two C modules compiled into one program
 *
 * This file is part of Dot.
 *
 * Dot is free software; you are free to copy and/or modify it under the
 * terms of the GNU General Public License (GPL) as published by the Free
 * Software Foundation - version 3 or, at your option, any later version.
 *
 * Dot is distributed in the hope that it will be useful, but without any
 * warranty; without even the implied warranty of merchantability or
 * fitness for a particular purpose. See the file COPYING for further
 * details.
 */

/* With this, Dot needs no Janet installed. The program finds Dot's
 * source beside it (../share/dot, from where the program itself is, or
 * $DOT_ROOT), and runs dot.janet's main, as `janet dot.janet` would.
 *
 *   dot [options] [files]       Dot
 *   dot --janet script [args]   run a Janet script, as janet would, with
 *                               the same modules found; Dot runs its
 *                               helper scripts this way
 *
 * All of Dot's Janet dependencies are in the program, found by name
 * with no file. The native modules are compiled in: Dot's own (imported
 * as ../build/dotnative), spork/json and spork/rawterm (which spork's
 * netrepl needs). The spork modules written in Janet are carried as
 * their source text (made into embedded.h by embed.awk), compiled when
 * first imported; their imports of each other (./path) are found the
 * same way. Janet libraries installed on the system (janet-braille, say)
 * are found as Janet finds them, in $JANET_PATH or the folder set when
 * building. */

#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "janet.h"
#include "embedded.h"

#ifdef _WIN32
#include <windows.h>
#else
#include <limits.h>
#include <unistd.h>
#endif

#ifndef DOT_JANET_PATH
#define DOT_JANET_PATH "/usr/local/lib/janet"
#endif

void dotnative_entry(JanetTable *env);
void spork_json_entry(JanetTable *env);
void spork_rawterm_entry(JanetTable *env);

/* What runs first, given the command line: it puts the modules in the
 * program where import finds them, then runs the script. */
static const char *boot =
    "(fn [args]\n"
    "  (def root (dyn :dot/root))\n"
    "  (def builtins (dyn :dot/builtins))\n"
    "  (def embedded (dyn :dot/embedded))\n"
    "  (put module/loaders :dot-builtin (fn [path &] (get builtins path)))\n"
    "  (put module/loaders :dot-embedded\n"
    "    (fn [path &]\n"
    "      (def env (make-env))\n"
    "      (put env :current-file path)\n"
    "      (put env :source path)\n"
    "      (var given false)\n"
    "      (run-context {:env env :source path\n"
    "                    :chunks (fn [buf _] (unless given (set given true) (buffer/push buf (embedded path))))\n"
    "                    :on-parse-error (fn [p where] (error (string path \": can't be read\")))\n"
    "                    :on-compile-error (fn [msg & _] (error (string path \": \" msg)))\n"
    "                    :on-status (fn [f x] (unless (= :dead (fiber/status f)) (propagate x f)))})\n"
    "      env))\n"
    "  # spork's own imports of each other are relative: ./path, from spork/sh.\n"
    "  (defn embedded-name [p]\n"
    "    (def from (string (dyn :current-file \"\")))\n"
    "    (def name (if (and (string/has-prefix? \"./\" p) (string/has-prefix? \"spork/\" from))\n"
    "                (string \"spork/\" (string/slice p 2))\n"
    "                p))\n"
    "    (when (embedded name) name))\n"
    "  (array/insert module/paths 0\n"
    "    [(fn [p] (cond (string/has-suffix? \"build/dotnative\" p) \"dotnative\"\n"
    "                   (index-of p [\"spork/json\" \"spork/rawterm\"]) p)) :dot-builtin]\n"
    "    [embedded-name :dot-embedded])\n"
    "  (def script? (= (get args 0) \"--janet\"))\n"
    "  (when (and script? (nil? (get args 1)))\n"
    "    (eprint \"dot --janet: which script?\")\n"
    "    (os/exit 2))\n"
    "  (def script (if script? (get args 1) (string root \"/dot.janet\")))\n"
    "  (def script-args (if script? (array/slice args 1) [script ;args]))\n"
    "  (setdyn :args script-args)\n"
    "  (def env (make-env))\n"
    "  (put env :args script-args)\n"
    "  (dofile script :env env :exit true)\n"
    "  (when-let [main (get-in env ['main :value])]\n"
    "    (main ;script-args)))\n";

/* The folder this program is in, without a slash at the end; or "." if
 * that can't be told. */
static void own_folder(char *out, size_t size) {
#ifdef _WIN32
    DWORD n = GetModuleFileNameA(NULL, out, (DWORD) size);
    if (n == 0 || n >= size) n = 0;
    out[n] = 0;
    char *slash = strrchr(out, '\\');
#else
    ssize_t n = readlink("/proc/self/exe", out, size - 1);
    if (n < 0) n = 0;
    out[n] = 0;
    char *slash = strrchr(out, '/');
#endif
    if (slash) *slash = 0;
    else strcpy(out, ".");
}

static void module_into(JanetTable *builtins, const char *name, void (*entry)(JanetTable *)) {
    JanetTable *env = janet_table(0);
    entry(env);
    janet_table_put(builtins, janet_cstringv(name), janet_wrap_table(env));
}

int main(int argc, char **argv) {
    char here[4096];
    char root[4200];
    own_folder(here, sizeof here);
    const char *given = getenv("DOT_ROOT");
    if (given && *given) snprintf(root, sizeof root, "%s", given);
    else snprintf(root, sizeof root, "%s/../share/dot", here);

    janet_init();
    JanetTable *env = janet_core_env(NULL);

    JanetTable *builtins = janet_table(0);
    module_into(builtins, "dotnative", dotnative_entry);
    module_into(builtins, "spork/json", spork_json_entry);
    module_into(builtins, "spork/rawterm", spork_rawterm_entry);
    janet_table_put(env, janet_ckeywordv("dot/builtins"), janet_wrap_table(builtins));
    JanetTable *sources = janet_table(0);
    for (int i = 0; embedded[i].name; i++)
        janet_table_put(sources, janet_cstringv(embedded[i].name), janet_cstringv(embedded[i].text));
    janet_table_put(env, janet_ckeywordv("dot/embedded"), janet_wrap_table(sources));
    janet_table_put(env, janet_ckeywordv("dot/root"), janet_cstringv(root));

    /* Dot runs its own scripts with this, as it would with janet. */
    char exe[4200];
    snprintf(exe, sizeof exe, "%s/%s", here, "dot");
#ifdef _WIN32
    snprintf(exe, sizeof exe, "%s\\dot.exe", here);
#endif
    janet_table_put(env, janet_ckeywordv("executable"), janet_cstringv(exe));
    JanetArray *janet_command = janet_array(2);
    janet_array_push(janet_command, janet_cstringv(exe));
    janet_array_push(janet_command, janet_cstringv("--janet"));
    janet_table_put(env, janet_ckeywordv("dot/janet-command"), janet_wrap_array(janet_command));

    const char *syspath = getenv("JANET_PATH");
    janet_table_put(env, janet_ckeywordv("syspath"),
                    janet_cstringv(syspath && *syspath ? syspath : DOT_JANET_PATH));

    Janet start;
    if (janet_dostring(env, boot, "dot-launcher", &start) || !janet_checktype(start, JANET_FUNCTION)) {
        fputs("dot: the launcher couldn't start Janet\n", stderr);
        return 1;
    }
    JanetArray *args = janet_array(argc);
    for (int i = 1; i < argc; i++) janet_array_push(args, janet_cstringv(argv[i]));
    Janet start_args[1] = { janet_wrap_array(args) };
    JanetFiber *fiber = janet_fiber(janet_unwrap_function(start), 64, 1, start_args);
    janet_gcroot(janet_wrap_fiber(fiber));
    fiber->env = env;
    int status = janet_loop_fiber(fiber);
    janet_deinit();
    return status;
}
