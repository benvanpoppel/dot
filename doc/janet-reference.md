---
title: Janet reference
---

Janet 1.43.0. First the language guide from the janet-lang.org site (copyright Calvin Rose and contributors, MIT licence), then every function, macro and value from Janet's own documentation strings. Written out by `make janet-reference`. c folds it to its sections, return opens the one you are on, o lists every entry, and search in that list finds a name.

# Introduction

## Installation

Janet is prebuilt for a few systems, but if you want to develop Janet, run Janet on a non-x86 system, or get the latest, you must build Janet from source.

### Windows

The recommended way to install on Windows is just to run the installer from the releases page. A Scoop package was maintained previously, but ongoing support is being dropped.

If you want to use `jpm` to install native extensions, you will also need to install Visual Studio, ideally a recent release (2019 or 2017 should work well). Then, running `jpm` from the x64 Native Tools Command Prompt should work for a 64-bit build, and from the Developer Command Prompt should work for 32-bit builds. Using these specific command prompts for `jpm` simply lets `jpm` use the Microsoft compiler to compile native modules on install.

### Linux

#### Arch Linux

You can install the latest stable version for Arch Linux from the official Arch Linux repositories by installing [janet](https://archlinux.org/packages/extra/x86_64/janet/).

#### Other Linux

See instructions below for compiling and installing from source.

### macOS

Janet is available for installation through the [homebrew](https://brew.sh/) package manager as `janet`. The latest version from git can be installed by adding the `--HEAD` flag.

    brew install janet

## Compiling and running from source

If you would like the latest version of Janet, are trying to run Janet on a platform that is not macOS or Windows, or would like to help develop Janet, you can build Janet from source. Janet only uses Make and batch files to compile on POSIX and Windows respectively. To configure Janet, edit the header file `src/conf/janetconf.h` before compilation.

### Non-root install (macOS and Unix-like)

To build and install Janet (and jpm) to a local or temporary directory tree instead of the default prefix of `/usr/local`, set the `PREFIX` environment variable while building and installing. You will like likely also want to update your path to point to `PREFIX/bin` to use `janet`, `jpm`, and any scripts installed via `jpm`.

    export PREFIX="$HOME"/.local
    make -j
    make install
    make install-jpm-git # you can also do this manually by reading the janet-lang/jpm.git readme
    export PATH="$PREFIX"/bin:"$PATH"

### macOS and Unix-like

On most platforms, use Make to build Janet. The resulting files (including the `janet` binary) will be in the `build/` directory.

    cd somewhere/my/projects/janet
    make
    make test

After building, run `make install` to install the `janet` binary and libraries. This will install in `/usr/local` by default, see the Makefile to customize.

Next, to install the Janet Project Manager tool (`jpm`), clone the [jpm repository](https://github.com/janet-lang/jpm), and from within that directory, run:

    [sudo] janet bootstrap.janet

### FreeBSD

FreeBSD build instructions are the same as the Unix-like build instructions, but you need `gmake` and `gcc` to compile.

    cd somewhere/my/projects/janet
    gmake CC=gcc
    gmake test CC=gcc

### Windows

1.  Install [Visual Studio](https://visualstudio.microsoft.com/downloads/#visual-studio-community-2022) or [Visual Studio Build Tools](https://visualstudio.microsoft.com/downloads/#build-tools-for-visual-studio-2022) (you will need the latest MSVC build tools and the Windows SDK components)
2.  Run a Visual Studio Command Prompt (`cl.exe` and `link.exe` need to be on the PATH)
3.  `cd` to the directory with Janet
4.  Run `build_win` to compile Janet.
5.  Run `build_win test` to make sure everything is working.

To install from source, first follow the steps above, then you will need to

1.  Install, or otherwise add to your PATH, the [WiX 3.11 Toolset](https://github.com/wixtoolset/wix3/releases)
2.  Run a Visual Studio Command Prompt (`cl.exe` and `link.exe` need to be on the PATH)
3.  `cd` to the directory with Janet
4.  Run `build_win dist`
5.  Then, lastly, execute the resulting `.msi` executable

### Meson

Janet also has a build file for [Meson](https://mesonbuild.com/), a cross-platform build system. This is not currently the main supported build system, but should work on any system that supports Meson. Meson also provides much better IDE integration than Make or batch files.

### Small builds

If you want to cut down on the size of the final Janet binary or library, you need to omit features and build with `-Os`. With Meson, this can look something like below:

    git clone https://github.com/janet-lang/janet.git
    cd janet
    meson setup SmallBuild
    cd SmallBuild
    meson configure -Dsingle_threaded=true -Dassembler=false -Ddocstrings=false \
        -Dreduced_os=true -Dsourcemaps=false -Dpeg=false \
        -Dint_types=false --optimization=s -Ddebug=false
    ninja
    # ./janet should be about 40% smaller than the default build as of 2019-10-13

You can also do this with the Makefile by editing `CFLAGS`, and uncommenting some lines in `src/conf/janetconf.h`.

## First program

Following tradition, a simple Janet program will print "Hello, World!".

Put the following code in a file named `hello.janet`, and run `janet hello.janet`:

``` janet
(print "Hello, World!")
```

The words "Hello, World!" should be printed to the console, and then the program should immediately exit. You now have a working Janet program!

Alternatively, run the program `janet` without any arguments to enter a REPL, or read-eval-print-loop. This is a mode where Janet works like a calculator, reading some input from the user, evaluating it, and printing out the result, all in an infinite loop. This is a useful mode for exploring or prototyping in Janet.

This hello world program is about the simplest program one can write, and consists of only a few pieces of syntax. The first element is the `print` symbol. This is a function that simply prints its arguments to the console. The second argument is the string literal "Hello, World!", which is the one and only argument to the print function. Lastly, the `print` symbol and the string literal are wrapped in parentheses, forming a tuple. In Janet, parentheses and also brackets form a tuple; brackets are used mostly when the resulting tuple is not a function call. The tuple above indicates that the function `print` is to be called with one argument, `"Hello, World"`.

All operations in Janet are in prefix notation: the name of the operator is the first value in the tuple, and the arguments passed to it are in the rest of the tuple. While this may be familiar in function calls, in Janet this idea extends to arithmetic and all control forms.

## Second program

If you create a "main" function, `janet` will automatically call that for you when you run your script. Here's an example that prints out the command line args tuple passed to your program, its length, and a greeting to the whomever's named first on the command line:

``` janet
#!/usr/bin/env janet

(defn print-greeting
  [greetee]
  (print "Hello, " greetee "!"))

(defn main
  [& args]
  (pp args) # pretty-prints the args tuple
  (print (length args))
  (print-greeting (get args 1)))
```

Output:

    $ ./foo.janet World Famous Fries
    ("./foo.janet" "World" "Famous" "Fries")
    4
    Hello, World!

## The core library

Janet has a built-in core library of hundreds of functions and macros. For efficient programming in Janet, it is good to be able to make use of many of these.

To see short documentation for a binding (aka docstring), use the `doc` macro in the REPL.

``` janet
# prints the docstring for defn
(doc defn)
```

The `doc` macro can also be used to search for binding names that contain a particular string by specifying a string instead of a symbol.

``` janet
# lists binding names containing the string "string"
(doc "string")
```

To see a list of all global bindings in the REPL, use the `doc` macro without arguments to print them out.

``` janet
(doc)
```

Note: see the `all-bindings` function for related functionality.

You can also browse and search the Core API page, a single page which contains for each global binding:

-   a link to its source code
-   its docstring
-   an in-progress list of examples
-   a link to community examples

Please note that the docstrings take for granted a certain degree of familiarity with Janet. The website content, source code, and examples may be helpful in interpreting the docstrings.

# Syntax and the Parser

A Janet program begins life as a text file, just a sequence of bytes like any other file on the system. Janet source files should be UTF-8 or ASCII encoded. Before Janet can compile or run the program, it must transform the source code into a data structure. Like Lisp, Janet source code is homoiconic - code is represented as Janet's core data structures - thus all the facilities in the language for the manipulation of tuples, strings and tables can easily be used for manipulation of the source code as well.

However, before Janet code transforms into a data structure, it must be read, or parsed, by the Janet parser. The parser, often called the reader in Lisp, is a machine that takes in plain text and outputs data structures which can be used by both the compiler and macros. In Janet, it is a parser rather than a reader because there is no code execution at reading time. This approach is safer and more straightforward, and makes syntax highlighting, formatting, and other syntax analysis simpler. While a parser is not extensible, in Janet the philosophy is to extend the language via macros rather than reader macros.

## `nil`, `true` and `false`

The values `nil`, `true` and `false` are all literals that can be entered as such in the parser.

``` janet
nil
true
false
```

## Symbols

Janet symbols are represented as a sequence of alphanumeric characters not starting with a digit or a colon. They can also contain the characters `!`, `@`, `$`, `%`, `^`, `&`, `*`, `-`, `_`, `+`, `=`, `:`, `<`, `>`, `.`, `?` as well as any Unicode codepoint not in the ASCII range.

By convention, most symbols should be all lower case and use dashes to connect words (sometimes called kebab case).

Symbols that come from another module will typically contain a slash that separates the name of the module from the name of the definition in the module.

``` janet
symbol
kebab-case-symbol
snake_case_symbol
my-module/my-function
*****
!%$^*__--__._+++===-crazy-symbol
*global-var*
你好
```

## Keywords

Janet keywords are like symbols that begin with the character `:`. However, they are used differently and treated by the compiler as a constant rather than a name for something. Keywords are used mostly for keys in tables and structs, or pieces of syntax in macros.

``` janet
:keyword
:range
:0x0x0x0
:a-keyword
::
:
```

## Numbers

Janet numbers are represented by IEEE 754 floating point numbers. The syntax is similar to that of many other languages as well. Numbers can be written in base 10, with underscores used to separate digits into groups. A decimal point can be used for floating point numbers. Numbers can also be written in other bases by prefixing the number with the desired base and the character `r`. For example, 16 can be written as `16`, `1_6`, `16r10`, `4r100`, or `0x10`. The `0x` prefix can be used for hexadecimal as it is so common. The radix must be written in base 10, and can be any integer from 2 to 36. For any radix above 10, use the letters as digits (not case sensitive).

``` janet
0
12
-65912
4.98
1.3e18
1.3E18
18r123C
11raaa&a
1_000_000
0xbeef
```

## Strings

Strings in Janet are surrounded by double quotes. Strings are 8-bit clean, meaning they can contain any arbitrary sequence of bytes, including embedded 0s. To insert a double quote into a string itself, escape the double quote with a backslash. For unprintable characters, you can either use one of a few common escapes, use the `\xHH` escape to escape a single byte in hexadecimal. The supported escapes are:

-   `\xHH` Escape a single arbitrary byte in hexadecimal.
-   `\n` Newline (ASCII 10)
-   `\t` Tab character (ASCII 9)
-   `\r` Carriage Return (ASCII 13)
-   `\0` Null (ASCII 0)
-   `\z` Null (ASCII 0)
-   `\f` Form Feed (ASCII 12)
-   `\e` Escape (ASCII 27)
-   `\"` Double Quote (ASCII 34)
-   `\uxxxx` Escape UTF-8 codepoint with 4 hex digits.
-   `\Uxxxxxx` Escape UTF-8 codepoint with 6 hex digits.
-   `\\` Backslash (ASCII 92)

Strings can also contain literal newline characters that will be ignored. This lets one define a multiline string that does not contain newline characters.

``` janet
# same as "Thisisastring"
"This
is
a
string"
```

### Long-strings

An alternative way of representing strings in Janet is the long-string, or the backquote-delimited string. A long-string can be defined to start with a certain number of backquotes, and will end the same number of backquotes. Long-strings do not contain escape sequences; all bytes will be parsed literally until the ending delimiter is found. This is useful for defining multi-line strings containing literal newline characters, unprintable characters, or strings that would otherwise require many escape sequences. Note that long-strings cannot be empty.

``` janet
# same as "This\nis\na\nstring."
``
This
is
a
string
``

# same as "This is\na string."
`
This is
a string.
`
```

Long-strings are often used for docstrings, as described in the Documentation chapter.

## Buffers

Buffers are similar to strings except they are mutable data structures. Strings in Janet cannot be mutated after being created, whereas a buffer can be changed after creation. The syntax for a buffer is the same as that for a string or long string, but the buffer must be prefixed with the `@` character.

``` janet
@""
@"Buffer."
@``Another buffer``
@`
Yet another buffer
`
```

## Tuples

Tuples are a sequence of whitespace separated values surrounded by either parentheses or brackets. The parser considers any of the characters ASCII 32, `\0`, `\f`, `\n`, `\r`, `\t`, or `\v` to be whitespace.

``` janet
(do 1 2 3)
[do 1 2 3]
```

Square brackets indicate that a tuple will be used as a tuple literal rather than a function call, macro call, or special form. The parser will set a flag on a tuple if it has square brackets to let the compiler know to compile the tuple into a constructor. The programmer can check if a tuple has brackets via the `tuple/type` function.

## Arrays

Arrays are the same as tuples, but have a leading `@` to indicate mutability.

``` janet
@(:one :two :three)
@[:one :two :three]
```

## Structs

Structs are represented by a sequence of whitespace-delimited key-value pairs surrounded by curly braces. The sequence is defined as key1, value1, key2, value2, etc. There must be an even number of items between curly braces or the parser will signal a parse error. Any value can be a key or value. Using `nil` or `math/nan` as a key, however, will drop that pair from the parsed struct.

``` janet
{}
{:key1 "value1" :key2 :value2 :key3 3}
{[1 2 3] [4 5 6]}
{@[] @[]}
{1 2 3 4 5 6}
```

## Tables

Tables have the same syntax as structs, except they have the `@` prefix to indicate that they are mutable.

``` janet
@{}
@{:key1 "value1" :key2 :value2 :key3 3}
@{[1 2 3] [4 5 6]}
@{@[] @[]}
@{1 2 3 4 5 6}
```

## Comments

Comments begin with a `#` character and continue until the end of the line. There are no multiline comments.

## Shorthand

Often called reader macros in other programming languages, Janet provides several shorthand notations for some forms. In Janet, this syntax is referred to as prefix forms and they are not extensible.

### `'x`

Shorthand for `(quote x)`

### `;x`

Shorthand for `(splice x)`

### `~x`

Shorthand for `(quasiquote x)`

### `,x`

Shorthand for `(unquote x)`

### `|(body $)`

Shorthand for `(short-fn (body $))`

These shorthand notations can be combined in any order, allowing forms like `''x` (`(quote (quote x))`), or `,;x` (`(unquote (splice x))`).

## Syntax Highlighting

For syntax highlighting, there is some preliminary Vim syntax highlighting in [janet.vim](https://github.com/janet-lang/janet.vim). Generic lisp syntax highlighting should, however, provide good results. One can also generate a `janet.tmLanguage` file for other programs with `make grammar` from the Janet source code.

## Grammar

For anyone looking for a more succinct description of the grammar, a PEG grammar for recognizing Janet source code is below. The PEG syntax is itself similar to EBNF. More info on the PEG syntax can be found in the PEG section.

``` janet
(def grammar
  ~{:ws (set " \t\r\f\n\0\v")
    :readermac (set "';~,|")
    :symchars (+ (range "09" "AZ" "az" "\x80\xFF") (set "!$%&*+-./:<?=>@^_"))
    :token (some :symchars)
    :hex (range "09" "af" "AF")
    :escape (* "\\" (+ (set `"'0?\abefnrtvz`)
                       (* "x" :hex :hex)
                       (* "u" [4 :hex])
                       (* "U" [6 :hex])
                       (error (constant "bad escape"))))
    :comment (* "#" (any (if-not (+ "\n" -1) 1)))
    :symbol :token
    :keyword (* ":" (any :symchars))
    :constant (* (+ "true" "false" "nil") (not :symchars))
    :bytes (* "\"" (any (+ :escape (if-not "\"" 1))) "\"")
    :string :bytes
    :buffer (* "@" :bytes)
    :long-bytes {:delim (some "`")
                 :open (capture :delim :n)
                 :close (cmt (* (not (> -1 "`")) (-> :n) '(backmatch :n)) ,=)
                 :main (drop (* :open (any (if-not :close 1)) :close))}
    :long-string :long-bytes
    :long-buffer (* "@" :long-bytes)
    :number (cmt (<- :token) ,scan-number)
    :raw-value (+ :comment :constant :number :keyword
                  :string :buffer :long-string :long-buffer
                  :parray :barray :ptuple :btuple :struct :dict :symbol)
    :value (* (any (+ :ws :readermac)) :raw-value (any :ws))
    :root (any :value)
    :root2 (any (* :value :value))
    :ptuple (* "(" :root (+ ")" (error "")))
    :btuple (* "[" :root (+ "]" (error "")))
    :struct (* "{" :root2 (+ "}" (error "")))
    :parray (* "@" :ptuple)
    :barray (* "@" :btuple)
    :dict (* "@" :struct)
    :main :root})
```

# Special Forms

This document serves as an overview of all of the special forms in Janet.

Tuples are used to represent function calls, macros, and special forms. Most functionality is exposed through functions, some through macros, and a minimal amount through special forms. Special forms are neither functions nor macros — they are used by the compiler to directly express a low-level construct that cannot be expressed through macros or functions. Special forms can be thought of as forming the real 'core' language of Janet. There are only 13 special forms in Janet.

## `(def name meta... value)`

This special form binds a value to a symbol. The symbol can be substituted for the value in subsequent expressions for the same result. A binding made by `def` is a constant and cannot be updated. A symbol can be redefined to a new value, but previous uses of the binding will refer to the previous value of the binding.

``` janet
(def anumber (+ 1 2 3 4 5))

(print anumber) # prints 15
```

`def` can also take a tuple, array, table or struct to perform destructuring on the value. This allows us to do multiple assignments in one `def`.

``` janet
(def [a b c] (range 10))
(print a " " b " " c) # prints 0 1 2

(def {:x x} @{:x (+ 1 2)})
(print x) # prints 3

(def [y {:x x}] @[:hi @{:x (+ 1 2)}])
(print y x) # prints hi3
```

`def` can also append metadata and a docstring to the symbol when in the global scope. If not in the global scope, the extra metadata will be ignored.

``` janet
(def mydef :private 3) # Adds the :private key to the metadata table.
(def mydef2 :private "A docstring" 4) # Add a docstring

# The metadata will be ignored here because mydef is
# not accessible outside of the do form.
(do
 (def mydef :private 3)
 (+ mydef 1))
```

## `(var name meta... value)`

Similar to `def`, but bindings set in this manner can be updated using set. In all other respects it is the same as `def`.

``` janet
(var a 1)
(defn printa [] (print a))

(printa) # prints 1
(++ a)
(printa) # prints 2
(set a :hi)
(printa) # prints hi
```

## `(fn name? args body...)`

Compile a function literal (closure). A function literal consists of an optional name, an argument list, and a function body. The optional name is allowed so that functions can more easily be recursive. The argument list is a tuple of named parameters, and the body is 0 or more forms. The function will evaluate to the last form in the body. The other forms will only be evaluated for side effects.

Functions also introduce a new lexical scope, meaning the `def`s and `var`s inside a function body will not escape outside the body.

``` janet
(fn []) # The simplest function literal. Takes no arguments and returns nil.
(fn [x] x) # The identity function
(fn identity [x] x) # The name will make stacktraces nicer
(fn [] 1 2 3 4 5) # A function that returns 5
(fn [x y] (+ x y)) # A function that adds its two arguments.

(fn [& args] (length args)) # A variadic function that counts its arguments.

# A function that doesn't strictly check the number of arguments.
# Extra arguments are ignored.
(fn [w x y z &] (tuple w w x x y y z z))

# For improved debugging, name with symbol or keyword
(fn alice [] :smile)
(fn :bob [] :sit)
```

For more information on functions, see the Functions section.

## `(do body...)`

Execute a series of forms for side effects and evaluates to the final form. Also introduces a new lexical scope without creating or calling a function.

``` janet
(do 1 2 3 4) # Evaluates to 4

# Prints 1, 2 and 3, then evaluates to (print 3), which is nil
(do (print 1) (print 2) (print 3))

# Prints 1
(do
 (def a 1)
 (print a))

# a is not defined here, so fails
a
```

## `(quote x)`

Evaluates to the literal value of the first argument. The argument is not compiled and is simply used as a constant value in the compiled code. Preceding a form with a single quote is shorthand for `(quote expression)`.

``` janet
(quote 1) # evaluates to 1
(quote hi) # evaluates to the symbol hi
(quote quote) # evaluates to the symbol quote

'(1 2 3) # Evaluates to a tuple (1 2 3)
'(print 1 2 3) # Evaluates to a tuple (print 1 2 3)
```

## `(if condition when-true when-false?)`

Introduce a branching construct. The first form is the condition, the second form is the form to evaluate when the condition is true, and the optional third form is the form to evaluate when the condition is false. If no third form is provided it defaults to `nil`.

The `if` special form will not evaluate the when-true or when-false forms unless it needs to - it is a lazy form, which is why it cannot be a function or macro.

The condition is considered false only if it evaluates to `nil` or `false` - all other values are considered `true`.

If when-true or when-false is evaluated, this is done in the context of a newly introduced lexical scope.

``` janet
(if true 10) # evaluates to 10
(if false 10) # evaluates to nil
(if true (print 1) (print 2)) # prints 1 but not 2
(if 0 (print 1) (print 2)) # prints 1
(if nil (print 1) (print 2)) # prints 2
(if @[] (print 1) (print 2)) # prints 1
```

## `(splice x)`

The `splice` special form is an interesting form that allows an array or tuple to be put into another form inline. It only has an effect in two places - as an argument in a function call or literal constructor, or as the argument to the unquote form. Outside of these two settings, the splice special form simply evaluates directly to its argument `x`. The shorthand for `splice` is prefixing a form with a semicolon. The `splice` special form has no effect on the behavior of other special forms, except as an argument to `unquote`.

In the context of a function call, `splice` will insert *the contents* of `x` in the parameter list.

``` janet
(+ 1 2 3) # evaluates to 6

(+ @[1 2 3]) # bad

(+ (splice @[1 2 3])) # also evaluates to 6

(+ ;@[1 2 3]) # Same as above

(+ ;(range 100)) # Sum the first 100 natural numbers

(+ ;(range 100) 1000) # Sum the first 100 natural numbers and 1000

[;(range 100)] # First 100 integers in a tuple instead of an array.

(def ;[a 10]) # this will not work as def is a special form.
```

Notice that this means we rarely need the `apply` function, as the `splice` operator is more flexible.

A `splice` form can also be used as the argument to an `unquote` form, where it will behave like an `unquote-splicing` special in Common Lisp. Using the short form of both of these specials, this can be abbreviated `,;some-array-expression`.

## `(while condition body...)`

The `while` special form compiles to a C-like `while` loop. The body of the form will be continuously evaluated until the condition is `false` or `nil`. Therefore, it is expected that the body will contain some side effects or the loop will go on forever. The `while` loop always evaluates to `nil`.

Note that the `while` special form introduces a new lexical scope.

``` janet
(var i 0)
(while (< i 10)
 (print i)
 (++ i))
```

## `(break value?)`

Break from a `while` loop or return early from a function. The `break` special form can only break from the inner-most loop. Since a `while` loop always returns `nil`, the optional `value` parameter has no effect when used in a `while` loop, but when returning from a function, the `value` parameter is the function's return value.

The `break` special form is most useful as a low level construct for macros. You should try to avoid using it in handwritten code, although it can be very useful for handling early exit conditions without requiring deeply indented code (try the `cond` macro first, though).

``` janet
# Breaking from a while loop
(while true
 (def x (math/random))
 (if (> x 0.95) (break))
 (print x))
```

``` janet
# Early exit example using (break)
(fn myfn
 [x]
 (if (= x :one) (break))
 (if (= x :three) (break x))
 (if (and (number? x) (even? x)) (break))
 (print "x = " x)
 x)

# Example using (cond)
(fn myfn
 [x]
 (cond
  (= x :one) nil
  (= x :three) x
  (and (number? x) (even? x)) nil
  (do
   (print "x = " x)
   x)))
```

## `(set l-value r-value)`

Update the value of the var `l-value` with the new `r-value`. The `set` special form will then evaluate to `r-value`.

The `r-value` can be any expression, and the `l-value` should be a bound var or a pair of a data structure and key. This allows set to behave like `setf` or `setq` in Common Lisp.

``` janet
(var x 10)
(defn prx [] (print x))
(prx) # prints 10
(set x 11)
(prx) # prints 11
(set x nil)
(prx) # prints nil

(def tab @{})
(set (tab :property) "hello")
(pp tab) # prints @{:property "hello"}
```

## `(quasiquote x)`

Similar to `(quote x)`, but allows for unquoting within `x`. This makes `quasiquote` useful for writing macros, as a macro definition often generates a lot of templated code with a few custom values. The shorthand for quasiquote is a leading tilde `~` before a form. With that form, `(unquote x)` will evaluate and insert `x` into the `unquote` form. The shorthand for `(unquote x)` is `,x`.

## `(unquote x)`

Unquote a form within a `quasiquote`. Outside of a `quasiquote`, `unquote` is invalid.

## `(upscope & body)`

Similar to `do`, `upscope` evaluates a number of forms and sequence and evaluates to the result of the last form. However, `upscope` does not create a new lexical scope, which means that bindings created inside it are visible in the scope where upscope is declared. This is useful for writing macros that make several def and var declarations at once.

``` janet
(upscope
 (def a 1)
 (def b 2)
 (def c 3)) # -> 3

(+ a b c) # -> 6
```

In general, use this macro as a last resort. There are other, often better ways to do this, including using destructuring.

``` janet
(def [a b c] [1 2 3])
```

# Numbers and Arithmetic

Any programming language will have some way to do arithmetic. Janet is no exception, and supports the basic arithmetic operators.

``` janet
# Prints 13
# (1 + (2*2) + (10/5) + 3 + 4 + (5 - 6))
(print (+ 1 (* 2 2) (/ 10 5) 3 4 (- 5 6)))
```

Just like the `print` function, all arithmetic operators are entered in prefix notation. Janet also supports the remainder operator, or `%`, which returns the remainder of division. For example, `(% 10 3)` is 1, and `(% 10.5 3)` is 1.5. The lines that begin with `#` are comments.

All Janet numbers are IEEE 754 double precision floating point numbers. They can be used to represent both integers and real numbers to a finite precision.

## Numeric literals

Numeric literals can be written in many ways. Numbers can be written in base 10, with underscores used to separate digits into groups. A decimal point can be used for floating point numbers. Numbers can also be written in other bases by prefixing the number with the desired base and the character 'r'. For example, 16 can be written as `16`, `1_6`, `16r10`, `4r100`, or `0x10`. The `0x` prefix can be used for hexadecimal as it is so common. The radix must be themselves written in base 10, and can be any integer from 2 to 36. For any radix above 10, use the letters as digits (not case sensitive).

Numbers can also be in scientific notation such as `3e10`. A custom radix can be used for scientific notation numbers (the exponent will share the radix). For numbers in scientific notation with a radix other than 10, use the `&` symbol to indicate the exponent rather than `e`.

Some example numbers:

``` janet
0
+0.0
-10_000
16r1234abcd
0x23.23
1e10
1.6e-4
7r343_111_266.6&+10 # a base 7 number in scientific notation.
# evaluates to 1.72625e+13 in base 10
```

Janet will allow some pretty wacky formats for numbers. However, no matter what format you write your number in, the resulting value will always be a double precision floating point number.

## Arithmetic functions

Besides the 5 main arithmetic functions, Janet also supports a number of math functions taken from the C library `<math.h>`, as well as bit-wise operators that behave like they do in C or Java. Functions like `math/sin`, `math/cos`, `math/log`, and `math/exp` will behave as expected to a C programmer. They all take either 1 or 2 numeric arguments and return a real number (never an integer!). Bit-wise functions are all prefixed with `b`. They are `bnot`, `bor`, `bxor`, `band`, `blshift`, `brshift`, and `brushift`. Bit-wise functions only work on integers.

See the Math API for information on functions in the `math/` namespace.

# Comparison Operators

Comparison operators are used for comparing values in Janet, in order to establish equality or ordering. Janet has two types of comparison operators, which we refer to as "primitive" comparison operators, and "polymorphic" comparison operators, respectively.

## Primitive Comparison Operators

The primitive comparison operators are `=`, `<`, `<=`, `>`, `>=`. In the simple case, each operator can be used to compare two values as follows: `(< a b)` will return true if a \< b, and false otherwise. Similarly `(= a b)` will be true only if a == b.

``` janet
(= 3 3) # -> true
(< 1 3) # -> true
(>= :a :a) # -> true

# strings compare lexicographically
(> "bar" "foo") # -> false

# keywords compare lexicographically by keyword name
(<= :bar :foo) # -> true

# nil always equals itself and only itself
(= nil nil) # -> true
```

More generally, each of these operators can take any number of arguments (from 0) and will return true if the arguments do not violate the ordering implied by the operator. So `(< 1 2 3)` returns true but `(> 3 2 4)` returns false. As an extreme, `(<)` returns true since its (nonexistent) arguments do not violate the ordering.

``` janet
(= 1 1 1) # -> true
(< 1 3 5) # -> true
(>= 3 1 7) # -> false
(> 1) # -> true
```

The primitive comparison operators provide a total ordering for all Janet types, but importantly, these operators compare values of different types in a way that the user might find surprising in at least two ways.

First, if two arguments of a primitive comparison are of different types, they will be ordered by Janet's internal type number. This is not necessarily what the user needs, for example, when comparing Janet int/s64 types to Janet numbers.

``` janet
# evaluates to false
(= (int/s64 1) (int/u64 1)) # -> false

# evaluates to true but this is due to the Janet internal type number
# for int/u64 types being greater than the internal type number for
# numbers!
(< 3 (int/u64 2)) # -> true
```

If you require comparison between types to be ordered by something other than type number (e.g. "numeric value") then, use the polymorphic comparison operators, described below.

Secondly, `=` does not compare the contents of buffers, arrays, tables, fibers, and some abstract types. Instead, it checks if the two values are the same object.

``` janet
# even though these have the same content they are NOT considered =
(= @"abc" @"abc") # -> false
(= @{:a 1} @{:a 1}) # -> false
(= @[:a :b] @[:a :b]) # -> false

# = returns true for the same value
(def x @{:a 1})
(= x x) # -> true

# = works as expected on immutable values
(= nil nil) # -> true
(= true true) # -> true
(= 1 1) # -> true
(= 'sym 'sym) # -> true
(= :kwd :kwd) # -> true
(= "abc" "abc") # -> true
(= [:a :b] [:a :b]) # -> true
(= {:a 1} {:a 1}) # -> true
```

## Polymorphic Comparison Operators

The polymorphic comparison operators are used for comparing different types in some manner rather than just by internal Janet type number. The semantics are determined by the types involved. The purpose of these operators is to allow comparison to work in some "less surprising" way (relative to the primitive comparison operators) when two types have a natural ordering between them.

The polymorphic comparison operators are `compare=`, `compare<`, `compare<=`, `compare>`, `compare>=`. In general, they work similarly to the primitive operators:

``` janet
(compare< 1 3) # -> true

# strings compare lexicographically
(compare> "bar" "foo") # -> false

# keywords compare lexicographically by keyword name
(compare<= :bar :foo) # -> true

# nil always equals itself and only itself
(compare= nil nil) # -> true

# just like <
(compare< 1 2 3) # -> true
```

However, when comparing between int/s64, int/u64, and number types, these operators will "do the right thing".

``` janet
# they are "semantically" equal
(compare= (int/s64 1) (int/u64 1)) # -> true

# semantically 3 is not < 2
(compare< 3 (int/u64 2)) # -> false
```

In general the polymorphic operators are slower than the primitive ones, so use the primitive ones unless you need the extra polymorphic features.

## Implementing Polymorphic Comparison

If you just want to use the polymorphic comparison for the built-in types, you can skip this section, which is about how to implement polymorphic comparison for your own types.

The polymorphic comparison operators all use a function called `compare` to establish an ordering between janet values. The `compare` function compares two values (here called `a` and `b`), and returns -1, 0, or 1 for `a < b`, `a = b`, `a > b` respectively. This result is used by the comparison operator, like `compare<`, to return false or true. (The comparison operators are extended to work for multiple arguments using multiple calls to `compare`). The algorithm for the `compare` function is as follows:

-   if `a` implements `:compare` and `(:compare a b)` is not nil, then return `(:compare a b)`
-   if `b` implements `:compare` and `(:compare b a)` is not nil, then return `(- (:compare b a))`
-   else return `(cond (< a b) -1 (= a b) 0 1)`

Since `compare` defers to the primitive operators as a last resort, the polymorphic comparison operators produce a total ordering of Janet types.

The compare method on an abstract type can be implemented in C, and the compare method for a table-based "object" can be implemented in Janet. For more information on the latter see the object oriented programming section and the prototypes section for more information on developing object oriented methods on tables.

## Deep Equality Operator

To compare the contents of mutable values, use the `deep=` function. This function compares buffers like strings, and recursively compares arrays and tables.

``` janet
(deep= [:a :b] [:a :b]) # -> true
(deep= {:a 1} {:a 1}) # -> true
(deep= "abc" "abc") # -> true

(deep= @{:x @[@{:a 1} 3 @"hi"] :y 2}
       @{:x @[@{:a 1} 3 @"hi"] :y 2}) # -> true

# deep= uses = for immutable values
(deep= @{:x (int/s64 1)}
       @{:x (int/u64 1)}) # -> false
```

# Bindings (def and var)

The `def` special form binds a symbol for later use. This kind of association between a symbol and a value is called a binding. Using (i.e. evaluating) an "unbound" symbol will raise an error.

``` janet
# bind some symbols to values (aka create some bindings)
(def a 100)
(def b (+ 1 a)) # -> 101
(def c (+ b b)) # -> 202
(def d (- c 100)) # -> 102

# compile error: unknown symbol x
(def e (+ a x))
```

Bindings created with `def` have lexical scoping and are constant; they cannot be changed after definition. For bindings that can be altered, like variables in other programming languages, use the `var` special form. The assignment special form `set` can then be used to update the binding.

Note that the terms "def" and "var" will sometimes be used to refer to the created bindings themselves (i.e. the associations between symbols and values).

``` janet
(def a 100)
a # -> 100

# compile error: cannot set constant
(set a 10)

a # -> 100

(var myvar 1)
myvar # -> 1

(set myvar 10)
myvar # -> 10
```

In the global scope, you can use the `:private` keyword in a `def` or `var` form to prevent the corresponding binding from being exported to code that imports your current module. You can also add documentation to a global function by passing a string to the `def` or `var` special forms.

Private bindings can also be created using the `def-` and `var-` macros. Use of the `:private` keyword may be more suited to the progammatic manipulation of code.

``` janet
(def mydef :private "This will have private scope. My doc here." 123)
(var myvar "docstring here" 321)

(def- mydef2 "Private, the sequel" 124)
(var- myvar2 "We can do sequels too!" 322)
```

### Scopes

Defs and vars (i.e. bindings) live inside what is called a scope. A scope is simply where the bindings are valid. If a binding is referenced outside of its scope, the compiler will throw an error. Scopes are useful for organizing your bindings and can provide flexibility in expressing your programs. There are two main ways to create a scope in Janet.

The first is to use the `do` special form. `do` executes a series of statements in a scope and evaluates to the last statement. Bindings created inside the form do not escape outside of its scope.

``` janet
(def a :outera)

(do
  (def a 1)
  (def b 2)
  (+ a b)) # -> 3

a # -> :outera

# compile error: unknown symbol b
b
```

Any attempt to reference the bindings created within the `do` form after it has finished executing will fail.

Note that in the example above, defining `a` inside the `do` form did not overwrite the original definition of `a` for the global scope. As the code in the example demonstrates, the original definition of `a` was still accessible after the `do` form. We say that `a` or its binding was "shadowed" within the `do` form.

Another way to create a scope is to create a closure. The `fn` special form does this by introducing a scope just like the `do` special form.

``` janet
(def a :first!)
a # -> :first!

(def f
  (fn []
    # a new scope has been introduced
    (def b a)
    # shadowing a's outer binding
    (def a :inner!)
    # after the following, the new scope "ends"
    @[b a]))

# binding created in f's scope are not valid here
a # -> :first!
# compile error: unknown symbol b
b

# f can access those bindings though
(f) # -> @[:first! :inner!]

# shadow a's original binding
(def a :second!)
a # -> :second!

# f's bindings unaffected by immediately previous shadowing
(f) # -> @[:first! :inner!]
```

It also possible to create new scopes using the `if` and `while` special forms. In both cases, bindings can be introduced in their respective "condition" portions and the bindings will be valid within the rest of each of the forms.

``` janet
# using def in if's condition
(defn f [x]
  (if (def n x)
    n
    (when (not n) :was-nil!)))

(f :something) # -> :something

(f nil) # -> :was-nil!

# using def in while's condition
(def arr @[2 1 0])
(while (def n (length arr))
  (array/pop arr)
  (when (zero? n) (break)))

arr # -> @[]
```

There is also a built-in macro, `let`, that does multiple `def`s at once, and then introduces a scope. `let` is a wrapper around a combination of a `do` and `def`s, and is the most "functional" way of creating bindings.

``` janet
(let [a 1
      b 2]
  (+ a b)) # -> 3
```

The above is equivalent to the earlier example using `do` and `def`.

Note that the special forms `def` and `var` do not introduce new scopes and the following sort of code is valid.

``` janet
(def a (def x 1))

a # -> 1
x # -> 1

(var b (var y 2))

b # -> 2
y # -> 2
```

# Flow

Janet has only two built in primitives to change flow while inside a function. The first is the `if` special form, which behaves as expected in most functional languages. It takes two or three parameters: a condition, an expression to evaluate to if the condition is Boolean true (ie: not `nil` or `false`), and an optional condition to evaluate to when the condition is `nil` or `false`. If the optional parameter is omitted, the `if` form evaluates to `nil`.

``` janet
(if (> 4 3)
  "4 is greater than 3"
  "4 is not greater then three") # Evaluates to the first statement

(if true
  (print "Hey")) # Will print

(if false
  (print "Oy!")) # Will not print
```

The second primitive control flow construct is the `while` loop. The `while` form behaves much the same as in many other programming languages, including C, Java, and Python. The `while` loop takes two or more parameters: the first is a condition (like in the `if` statement), that is checked before every iteration of the loop. If it is `nil` or `false`, the `while` loop ends and evaluates to `nil`. Otherwise, the rest of the parameters will be evaluated sequentially and then the program will return to the beginning of the loop.

``` janet
# Loop from 100 down to 1 and print each time
(var i 100)
(while (pos? i)
  (print "the number is " i)
  (-- i))

# Print ... until a random number in range [0, 1) is >= 0.9
# (math/random evaluates to a value between 0 and 1)
(while (> 0.9 (math/random))
  (print "..."))
```

Besides these special forms, Janet has many macros for both conditional testing and looping that are much better for the majority of cases. For conditional testing, the `cond`, `case`, and `when` macros can be used to great effect. `cond` can be used for making an if-else chain, where using just raw `if` forms would result in many parentheses. `case` is similar to `switch` in C without fall-through, or `case` in some Lisps, though simpler. `when` is like `if`, but returns `nil` if the condition evaluates to `nil` or `false`, similar to the macro of the same name in Common Lisp and Clojure. For looping, `loop`, `seq`, and `generate` implement Janet's form of list comprehension, as in Python or Clojure.

# Functions

Janet is a functional language - that means that one of the basic building blocks of your program will be defining functions (the other is using data structures). Because Janet is a Lisp-like language, functions are values just like numbers or strings - they can be passed around and created as needed.

Functions can be defined with the `defn` macro, like so:

``` janet
(defn triangle-area
 "Calculates the area of a triangle."
 [base height]
 (print "calculating area of a triangle...")
 (* base height 0.5))
```

A function defined with `defn` consists of a name, a number of optional flags for `def`, and finally a function body. The example above is named triangle-area and takes two parameters named base and height. The body of the function will print a message and then evaluate to the area of the triangle.

Once a function like the above one is defined, the programmer can use the `triangle-area` function just like any other, say `print` or `+`.

``` janet
# Prints "calculating area of a triangle..." and then "25"
(print (triangle-area 5 10))
```

Note that when nesting function calls in other function calls like above (a call to `triangle-area` is nested inside a call to `print`), the inner function calls are evaluated first. Additionally, arguments to a function call are evaluated in order, from first argument to last argument).

Because functions are first-class values like numbers or strings, they can be passed as arguments to other functions as well.

``` janet
(print triangle-area)
```

This prints the location in memory of the function `triangle-area`.

Functions don't need to have names. The `fn` keyword can be used to introduce function literals without binding them to a symbol.

``` janet
# Evaluates to 40
((fn [x y] (+ x x y)) 10 20)
# Also evaluates to 40
((fn [x y &] (+ x x y)) 10 20)

# Will throw an error about the wrong arity
((fn [x] x) 1 2)
# Will not throw an error about the wrong arity
((fn [x &] x) 1 2)
```

The first expression creates an anonymous function that adds twice the first argument to the second, and then calls that function with arguments 10 and 20. This will return (10 + 10 + 20) = 40.

Another way an anonymous function can be created is via the `|` reader macro (or the equivalent `short-fn` macro):

``` janet
# These are functionally equivalent
((fn [x] (+ x x)) 1) # -> 2
(|(+ $ $) 1) # -> 2

# Multiple arguments may be referenced
(|(+ $0 $1 $2) 1 2 3) # -> 6

# All arguments can be accessed as a tuple
(|(map inc $&) -1 0 1 2) # -> @[0 1 2 3]

# | is shorthand for (short-fn ...)
((short-fn (+ $ $)) 1) # -> 2

# Other constructs can be used after |
(|[:x $] :y) # -> [:x :y]
(|{:a $0 :b $1} 1 2) # -> {:a 1 :b 2}

# Will throw an error about the wrong arity
(|(inc $) 1 2)
# Will not throw an error about the wrong arity
(|(get $& 0) 1 2)
```

Within the above sorts of contexts the symbol `$` refers to the first (or zero-th) argument. Similarly, `$0`, `$1`, etc. refer to the arguments at index 0, 1, etc. and `$&` refers to all remaining arguments as a tuple.

There is a common macro `defn` that can be used for creating functions and immediately binding them to a name. `defn` works as expected at both the top level and inside another form. There is also the corresponding macro `defmacro` that does the same kind of wrapping for macros.

``` janet
(defn myfun [x y]
 (+ x x y))

# You can think of defn as a shorthand for def and fn together
(def myfun-same (fn [x y]
            (+ x x y)))

(myfun 3 4) # -> 10
```

Janet has many macros provided for you (and you can write your own). Macros are just functions that take your source code and transform it into some other source code, usually automating some repetitive pattern for you.

## Optional arguments

Most Janet functions will raise an error at runtime if not passed exactly the right number of arguments. Sometimes, you want to define a function with optional arguments, where the arguments take a default value if not supplied by the caller. Janet has support for this via the `&opt` symbol in parameter lists, where all parameters after `&opt` are `nil` if not supplied.

``` janet
(defn my-opt-function
 "A dumb function with optional arguments."
 [a b c &opt d e f]
 (default d 10)
 (default e 11)
 (default f 12)
 (+ a b c d e f))
```

The `default` macro is a useful macro for setting default values for parameters. If a parameter is `nil`, `default` will redefine it to a default value.

## Variadic functions

Janet also provides first-class support for variadic functions. Variadic functions can take any number of parameters, and gather them up into a tuple. To define a variadic function, use the `&` symbol as the second to last item of the parameter list. Parameters defined before the last variadic argument are not optional, unless specified as so with the `&opt` symbol.

``` janet
(defn my-adder
 "Adds numbers in a dubious way."
 [& xs]
 (var accum 0)
 (each x xs
  (+= accum (- (* 2 x) x)))
 accum)

(my-adder 1 2 3) # -> 6
```

## Ignoring extra arguments

Sometimes you may want to have a function that can take a number of extra arguments but not use them. This happens because a function may be part of an interface, but the function itself doesn't need those arguments. You can write a function that will simply drop extra parameters by adding `&` as the last parameter in the function.

``` janet
(defn ignore-extra
 [x &]
 (+ x 1))

(ignore-extra 1 2 3 4 5) # -> 2
```

## Keyword-style arguments

Sometimes, you want a function to have many arguments, and calling such a function can get confusing without naming the arguments in the call. One solution to this problem is passing a table or struct with all of the arguments you want to use. This is in general a good approach, as now your original arguments can be identified by the keys in the struct.

``` janet
(defn make-recipe
  "Create some kind of cake recipe..."
  [args]
  (def dry [(args :flour) (args :sugar) (args :baking-soda)])
  (def wet [(args :water) (args :eggs) (args :vanilla-extract)])
  {:name "underspecified-cake" :wet wet :dry dry})

# Call with an argument struct
(make-recipe
 {:flour 1
  :sugar 1
  :baking-soda 0.5
  :water 2
  :eggs 2
  :vanilla-extract 0.5})
```

This is often good enough, but there are a couple downsides. The first is that our semantic arguments are not documented, the docstring will just have a single argument "args" which is not helpful. The docstring should have some indication of the keys that we expect in the struct. We also need to write out an extra pair of brackets for the struct - this isn't a huge deal, but it would be nice if we didn't need to write this explicitly.

We can solve this first problem by using destructuring in the argument.

``` janet
(defn make-recipe-2
  "Create some kind of cake recipe with destructuring..."
 [{:flour flour
   :sugar sugar
   :baking-soda soda
   :water water
   :eggs eggs
   :vanilla-extract vanilla}]
 (def dry [flour sugar soda])
 (def wet [water eggs vanilla])
 {:name "underspecified-cake" :wet wet :dry dry})

# We can call the function in the same manner as before.
(make-recipe-2
 {:flour 1
  :sugar 1
  :baking-soda 0.5
  :water 2
  :eggs 2
  :vanilla-extract 0.5})
```

The docstring of the improved function will contain a list of arguments that our function takes. To fix the second issue, we can use the &keys symbol in a function parameter list to automatically create our big argument struct for use on invocation.

``` janet
(defn make-recipe-3
  "Create some kind of recipe using &keys..."
  [&keys {:flour flour
          :sugar sugar
          :baking-soda soda
          :water water
          :eggs eggs
          :vanilla-extract vanilla}]
  (def dry [flour sugar soda])
  (def wet [water eggs vanilla])
  {:name "underspecified-cake" :wet wet :dry dry})

# Calling this function is a bit different now - no struct
(make-recipe-3
  :flour 1
  :sugar 1
  :baking-soda 0.5
  :water 2
  :eggs 2
  :vanilla-extract 0.5)
```

Usage of this last variant looks cleaner than the previous two recipe-making functions, but there is a caveat. Having all of the arguments packaged as a struct is often useful, as the struct can be passed around and threaded through an application efficiently. Functions that require many arguments often pass those arguments to subroutines, so in practice this issue is quite common. The `&keys` syntax is therefore most useful where terseness and visual clarity is more important.

It is not difficult to convert between the two calling styles, if need be. To pass a struct to a function that expects `&keys`-style arguments, the `kvs` function works well. To convert arguments in the other direction, from `&keys`-style to a single struct argument, is trivial - just wrap your arguments in curly brackets!

``` janet
(def args
  {:flour 1
   :sugar 1
   :baking-soda 0.5
   :water 2
   :eggs 2
   :vanilla-extract 0.5})

# Turn struct into an array key, value, key, value, ... and splice into a call
(make-recipe-3 ;(kvs args))
```

Note that what follows `&keys` does not have to be a struct and can instead be a single symbol. The symbol can then be used as a name within the function body for a struct containing the passed keys and values:

``` janet
(defn feline-counter
  [&keys animals]
  (if-let [n-furries (get animals :cat)]
    (printf "Awww, I see %d cat(s)!" n-furries)
    (print "Shucks, where are my friends?")))

(feline-counter :ant 1 :bee 2 :cat 3)
```

## Optional Flags

As a matter of style, some Janet functions allow you to optionally pass in multiple flags from a given set, as a single argument. (A "set" in the generic sense --- Janet doesn't have a `set` type.)

For example, if your `foo` function takes a string argument, and may also be passed zero or more flags from the set `:a`, `:b`, and `:c`, you could call `foo` like so:

``` janet
(foo "hi")       # No flags passed.
(foo "hi" :a)    # Just the `:a` flag.
(foo "hi" :ab)   # The `:a` and `:b` flags.
(foo "hi" :ba)   # Same.
(foo "hi" :cab)  # All three flags specified.
```

The pattern is similar to passing multiple flags to a command in the shell:

    $ my-command -abc      # is like
    $ my-command -a -b -c

but with Janet we're using `:` instead of `-`.

An example of using optional flags in your own functions:

``` janet
#!/usr/bin/env janet

(defn my-cool-string
  ``Decorates `some-str` with stars around it.

  `flags` is set of flags; it is a keyword where each
  character indicates a flag from this set:

    * `:u` --- uppercase the string too.
    * `:b` --- put braces around it as well.

  Returns the decorated string.
  ``
  [some-str &opt flags]
  (var u-flag-set false)
  (var b-flag-set false)
  (when flags
    (set u-flag-set (string/check-set flags :u))
    (set b-flag-set (string/check-set flags :b)))
  (let [s (string "*" some-str "*")
        s (if u-flag-set (string/ascii-upper s) s)
        s (if b-flag-set (string "{" s "}")     s)]
    s))

(print (my-cool-string "I ♥ Janet"))      # *I ♥ Janet*
(print (my-cool-string "I ♥ Janet" :u))   # *I ♥ JANET*
(print (my-cool-string "I ♥ Janet" :b))   # {*I ♥ Janet*}
(print (my-cool-string "I ♥ Janet" :ub))  # {*I ♥ JANET*}
```

Built-in Janet functions that utilize this style include `file/open`, `fiber/new`, and `os/execute`.

## Named arguments

Starting in version 1.23.0, functions support named arguments. This is a more convenient syntax for keyword arguments. Functions with named arguments are implicitly variadic and will not reject badly named arguments. All symbols after the `&named` symbol in the parameter list need to be passed to the function as arguments preceded by a keyword of the same name.

``` janet
(defn named-fn
  [x &named person1 person2]
  (print "giving " x " to " person1)
  (print "giving " x " to " person2))

(named-fn "apple" :person1 "bob" :person2 "sally")
```

# Strings, Keywords, and Symbols

Janet supports several varieties of types that can be used as labels for things in your program. The most useful type for this purpose is the keyword type. A keyword begins with a colon, and then contains 0 or more alphanumeric or a few other common characters. For example, `:hello`, `:my-name`, `::`, and `:ABC123_-*&^%$` are all keywords.

Keywords, symbols, and strings all behave similarly and can be used as keys for tables and structs. Symbols and keywords are optimized for fast equality checks, so are preferred for table keys. Keywords, symbols, and strings are all immutable.

``` janet
# Evaluates to :monday
:monday

# Will throw a compile error as monday is not defined
monday

# Quote it - evaluates to the symbol monday
'monday

# Our first define, 'monday'
(def monday "It is monday")

# Now the evaluation should work - monday evaluates to "It is monday"
monday
```

## Keywords

The most common thing to do with a keyword is to check it for equality or use it as a key into a table or struct.

``` janet
# Evaluates to true
(= :hello :hello)

# Evaluates to false, everything in janet is case sensitive
(= :hello :HeLlO)

# Look up into a struct - evaluates to 25
(get {
    :name "John"
    :age 25
    :occupation "plumber"
} :age)
```

## Symbols

The difference between symbols and keywords is that keywords evaluate to themselves, while symbols evaluate to whatever they are bound to. To have a symbol evaluate to itself, it must be quoted.

## Strings

Strings can be used similarly to keywords, but their primary usage is for defining either text or arbitrary sequences of bytes. Strings (and symbols) in Janet are what is sometimes known as "8-bit clean"; they can hold any number of bytes, and are completely unaware of things like character encodings. This is completely compatible with ASCII and UTF-8, two of the most common character encodings. By being encoding-agnostic, Janet strings can be simple, fast, and useful for other uses besides holding text.

Literal text can be entered inside double quotes, as we have seen above.

``` janet
"Hello, this is a string."

# We can also add escape characters for newlines, double quotes, backslash,
# tabs, etc.
"Hello\nThis is on line two\n\tThis is indented\n"

# If your double-quoted string spans multiple lines, newline characters will
# be removed but other whitespace is preserved.
"Hello, this
    is al
l one line
here."   # -> "Hello, this    is all one linehere."

# For long-strings where you don't want to type a lot of escape characters,
# you can use 1 or more backticks (`) to delimit a string.
# To close this string, simply repeat the opening sequence of backticks
``
This is a string.
Line 2
    Indented
"We can just type quotes here", and backslashes \ no problem.
``
```

Strings, symbols, and keywords can all contain embedded UTF-8. It is recommended that you embed UTF-8 literally in strings rather than escaping it if it is printable.

``` janet
"Hello, 👍"
```

### Substrings

The `string/slice` function is used to get substrings from a string. Negative integers can be used to index from the end of the string.

One way to think of how the slice indices work is to imagine them referring to imaginary spaces or boundaries between the values:

  "abc"                  a         b         c    
  ----------------- ---- ---- ---- ---- ---- ---- ----
  byte values            97        98        99   
  value index            0         1         2    
  slice index       0         1         2         3
  slice index (-)   -4        -3        -2        -1

Sub-ranges are then specified by "bounding" values using the slice indices:

``` janet
(string/slice "abc" 1 3) # -> "bc"
(string/slice "abc" 1 2) # -> "b"

# negative slice indices work too
(string/slice "abc" -4 -2) # -> "ab"

# negative and non-negative slice indices can be mixed
(string/slice "abc" -2 3) # -> "c"
(string/slice "abc" 2 -1) # -> "c"

# only one slice index means through the end
(string/slice "abc" 1) # -> "bc"

# no slice indices means make a copy
(string/slice "abc") # -> "abc"
```

Slice indexing works in the same way for the other slicing functions: `array/slice`, `buffer/slice`, `keyword/slice`, `symbol/slice`, `tuple/slice`, and `slice`.

It is also used for `array/insert` and `array/remove`.

This is in contrast to ordinary value indexing which refers directly to the values at specific indices:

``` janet
# strings are made of bytes (values between 0 and 255)
(get "abc" 0) # -> 97
(get "abc" 1) # -> 98
(get "abc" 2) # -> 99

(string/bytes "abc") # -> [97 98 99]

# use string/format to convert bytes to a string
(string/format "%c%c%c"
               ;(string/bytes "abc")) # -> "abc"

# ...or use string/from-bytes
(string/from-bytes ;(string/bytes "abc")) # -> "abc"
```

### Finding substrings

Janet has multiple functions for finding and replacing strings. The Janet string finding functions do not work on patterns or regular expressions; they only work on string literals. For more flexible searching and replacing, see the PEG section.

``` janet
(string/find "h" "h h h h") #-> 0
(string/find-all "h" "h h h h") #-> @[0 2 4 6]
(string/replace "a" "b" "a a a a") #-> "b a a a"
(string/replace-all "a" "b" "a a a a") #-> "b b b b"
```

### Splitting strings

The `string/split` function can be used to split strings or buffers on a delimiting character. This can be used as a quick and dirty function for getting fields from a CSV line or words from a sentence.

``` janet
(string/split "," "abc,def,ghi") #-> @["abc" "def" "ghi"]
(string/split " " "abc def ghi") #-> @["abc" "def" "ghi"]
```

### Concatenating strings

There are many ways to concatenate strings. The first, most common way is the `string` function, which takes any number of arguments and creates a string that is the concatenation of all of the arguments.

``` janet
(string "abc" 123 "def") # -> "abc123def"
```

The second way is the `string/join` function, which takes an array or tuple of strings and joins them together. `string/join` can also take an optional separator string which is inserted between items in the array. All items in the array or tuple must be byte sequences.

``` janet
(string/join @["abc" "123" "def"]) #-> "abc123def"
(string/join @["abc" "123" "def"] ",") # -> "abc,123,def"
```

This has the advantage over the `string` function that one can specify a separator. Otherwise, the behavior can be easily emulated using the `splice` special form.

``` janet
(= (string ;@["a" "b" "c"])
   (string/join @["a" "b" "c"])) # -> true
```

### Upper and lower case

The string library also provides facilities for converting strings to upper case and lower case. However, only ASCII characters will be transformed. The functions `string/ascii-upper` and `string/ascii-lower` return a new string that has all character in the appropriate case.

``` janet
(string/ascii-upper "aBcdef--*") #-> "ABCDEF--*"
(string/ascii-lower "aBc676A--*") #-> "abc676a--*"
```

# Looping

A very common and essential operation in all programming is looping. Most languages support looping of some kind, either with explicit loops or recursion. Janet supports both recursion and a primitive `while` loop. While recursion is useful in many cases, sometimes it is more convenient to use an explicit loop to iterate over a type like an array.

## Example 1: Iterating over a range

Suppose you want to calculate the sum of the first 10 natural numbers 0 through 9. There are many ways to carry out this explicit calculation. A succinct way in Janet is:

``` janet
(+ ;(range 10))
```

We will limit ourselves however to using explicit looping and no functions like `(range n)` which generate a list of natural numbers for us.

For our first version, we will use only the `while` form to iterate, similar to how one might sum natural numbers in a language such as C.

``` janet
(var total 0)
(var i 0)
(while (< i 10)
  (+= total i)
  (++ i))
(print total) # prints 45
```

This is a very imperative program, and it is not the best way to write this in Janet. We are manually updating a counter `i` in a loop. Using the macros `+=` and `++`, this style of code is similar in density to C code. It is recommended to instead use either macros (such as the `loop` or `for` macros) or a functional style in Janet.

Since this is such a common pattern, Janet has a macro for this exact purpose. The `(for x start end body)` form captures this behavior of incrementing a counter in a loop.

``` janet
(var total 0)
(for i 0 10 (+= total i))
(print total) # prints 45
```

We have completely wrapped the imperative counter in a macro. The `for` macro, while not very flexible, is very terse and covers a common case of iteration: iterating over an integer range. The `for` macro will be expanded to something very similar to our original version with a `while` loop.

We can do something similar with the more flexible `loop` macro.

``` janet
(var total 0)
(loop [i :range [0 10]] (+= total i))
(print total) # prints 45
```

This is slightly more verbose than the `for` macro, but can be more easily extended. Let's say that we wanted to only count even numbers towards the sum. We can do this easily with the `loop` macro.

``` janet
(var total 0)
(loop [i :range [0 10] :when (even? i)] (+= total i))
(print total) # prints 20
```

The `loop` macro has several verbs (e.g. `:range`) and modifiers (e.g. `:when`) that let the programmer more easily generate common looping idioms. The `loop` macro is similar to the Common Lisp `loop` macro, but smaller in scope and with a much simpler syntax. As with the `for` macro, the `loop` macro expands to similar code as our original `while` expression.

## Example 2: Iterating over bytes and indexed types

Some common usages for iteration in programming languages include iterating over characters in a string, items in an array, or values in a table.

Say we have an array of names that we want to print out. We will again start with a simple `while` loop which we will refine into more idiomatic expressions.

First, we will define our array of names:

``` janet
(def names
  @["Jean-Paul Sartre"
    "Bob Dylan"
    "Augusta Ada King"
    "Frida Kahlo"
    "Harriet Tubman"])
```

With our array of names, we can use a `while` loop to iterate through the indices of `names`, get the values, and then print them.

``` janet
(var i 0)
(def len (length names))
(while (< i len)
  (print (get names i))
  (++ i))
```

This is rather verbose. Janet provides the `each` macro for iterating through the items in a tuple or array, or the bytes in a buffer, keyword, symbol, or string.

``` janet
(each name names (print name))
```

We can also use the `loop` macro for this case as well using the `:in` verb.

``` janet
(loop [name :in names] (print name))
```

Lastly, we can use the `map` function to apply a function over each value in the array.

``` janet
(map print names)
```

The `each` macro is actually more flexible than the normal loop, as it is able to iterate over types that are not like arrays. For example, `each` will iterate over the values in a table.

## Example 3: Iterating over a dictionary

In the previous example, we iterated over the values in an array. Another common use of looping in a Janet program is iterating over the keys or values in a table. We cannot use the same method as iterating over an array because a table or struct does not contain a known integer range of keys. Instead we rely on a function `next`, which allows us to visit each of the keys in a struct or table. Note that iterating over a table will not visit the prototype table.

As an example, let's iterate over a table of letters to a word that starts with that letter. We will print out the words to our simple children's book.

``` janet
(def alphabook
  @{"A" "Apple"
    "B" "Banana"
    "C" "Cat"
    "D" "Dog"
    "E" "Elephant"})
```

As before, we can evaluate this loop using only a `while` loop and the `next` function. The `next` function is the primary way to iterate in Janet, and is overloaded to support suitable types. Given an instance of an appropriate type and a key, it returns the next key in the instance. If there are no more keys left, it returns `nil`.

``` janet
(var key (next alphabook nil))
(while (not= nil key)
  (print key " is for " (get alphabook key))
  (set key (next alphabook key)))
```

However, we can do better than this with the `loop` macro using the `:pairs` or `:keys` verbs.

``` janet
(loop [[letter word] :pairs alphabook]
  (print letter " is for " word))
```

Using the `:keys` verb and shorthand notation for iterating over the keys in a type:

``` janet
(loop [letter :keys alphabook]
  (print letter " is for " (alphabook letter)))
```

As an alternative to the `loop` macro here, we can also use the macros `eachk` and `eachp`, which behave like `each` but `loop` over the keys of a type and the key-value pairs in a type, respectively.

Tables and structs can be called like functions that look up their arguments. This allows for writing shorter code than what is possible with `(get alphabook letter)`.

We can also use the core library functions `keys` and `pairs` to get arrays of the keys and pairs respectively of the alphabook.

``` janet
(loop [[letter word] :in (pairs alphabook)]
  (print letter " is for " word))

(loop [letter :in (keys alphabook)]
  (print letter " is for " (alphabook letter)))
```

Notice that iteration through the table is in no particular order. Iterating over the keys of a table or struct guarantees no order. If you want to iterate in a specific order, use a different type or the apply `sort` function.

Note that the above examples can also be expressed as:

``` janet
(loop [[letter word] :pairs alphabook]
  (print letter " is for " word))

(loop [letter :keys alphabook]
  (print letter " is for " (alphabook letter)))
```

# Macros

Janet supports macros: routines that take code as input and return transformed code as output. A macro is like a function, but transforms the code itself rather than data, so it is more flexible in what it can do than a function. Macros let you extend the syntax of the language itself.

You have seen some macros already. The `let`, `loop`, and `defn` forms are macros. When the compiler sees a macro, it evaluates the macro and then compiles the result. We say the macro has been **expanded** after the compiler evaluates it. A simple version of the `defn` macro can be thought of as transforming code of the form

``` janet
(defn1 myfun [x] body)
```

into

``` janet
(def myfun (fn myfun [x] body))
```

We could write such a macro like so:

``` janet
(defmacro defn1 [name args body]
 (tuple 'def name (tuple 'fn name args body)))
```

There are a couple of issues with this macro, but it will work for simple functions quite well.

The first issue is that our `defn1` macro can't define functions with multiple expressions in the body. We can make the macro variadic, just like a function. Here is a second version of this macro:

``` janet
(defmacro defn2 [name args & body]
 (tuple 'def name (apply tuple 'fn name args body)))
```

Great! Now we can define functions with multiple elements in the body.

We can still improve this macro even more though. First, we can add a docstring to it. If someone is using the function later, they can use `(doc defn3)` to get a description of the function. Next, we can rewrite the macro using Janet's builtin quasiquoting facilities.

``` janet
(defmacro defn3
 "Defines a new function."
 [name args & body]
 ~(def ,name (fn ,name ,args ,;body)))
```

This is functionally identical to our previous version `defn2`, but written in such a way that the macro output is more clear. The leading tilde `~` is shorthand for the `(quasiquote x)` special form, which is like `(quote x)` except we can unquote expressions inside it. The comma in front of `name` and `args` is an unquote, which allows us to put a value in the quasiquote. Without the unquote, the symbol `name` would be put in the returned tuple, and every function we defined would be called `name`!

Similar to `name`, we must also unquote `body`. However, a normal unquote doesn't work. See what happens if we use a normal unquote for `body` as well.

``` janet
(def name 'myfunction)
(def args '[x y z])
(defn body '[(print x) (print y) (print z)])

~(def ,name (fn ,name ,args ,body))
# -> (def myfunction (fn myfunction (x y z) ((print x) (print y) (print z))))
```

There is an extra set of parentheses around the body of our function! We don't want to put the body **inside** the form `(fn args ...)`, we want to **splice** it into the form. Luckily, Janet has the `(splice x)` special form for this purpose, and a shorthand for it, the `;` character. When combined with the unquote special, we get the desired output:

``` janet
~(def ,name (fn ,name ,args ,;body))
# -> (def myfunction (fn myfunction (x y z) (print x) (print y) (print z)))
```

## Accidental Binding Capture

Sometimes when we write macros, we must generate symbols for local bindings. Ignoring that this could be written as a function, consider the following macro:

``` janet
(defmacro max1
 "Get the max of two values."
 [x y]
 ~(if (> ,x ,y) ,x ,y))
```

This almost works, but will evaluate both `x` and `y` twice. This is because both show up in the macro twice. For example, `(max1 (do (print 1) 1) (do (print 2) 2))` will print both 1 and 2 twice, which would be surprising to a user of this macro.

We can do better:

``` janet
(defmacro max2
 "Get the max of two values."
 [x y]
 ~(let [x ,x
        y ,y]
    (if (> x y) x y)))
```

Now we have no double evaluation problem! But we now have an even more subtle problem. What happens in the following code?

``` janet
(def x 10)
(max2 8 (+ x 4))
```

We want the maximum to be 14, but this will actually evaluate to 12! This can be understood if we expand the macro. You can expand a macro once in Janet using the `(macex1 x)` function. (To expand macros until there are no macros left to expand, use `(macex x)`. Be careful: Janet has many macros, so the full expansion may be almost unreadable).

``` janet
(macex1 '(max2 8 (+ x 4)))
# -> (let (x 8 y (+ x 4)) (if (> x y) x y))
```

After expansion, `y` wrongly refers to the `x` inside the macro (which is bound to 8) rather than the `x` defined to be 10. The problem is the reuse of the symbol `x` inside the macro, which overshadowed the original binding. This problem is called the [hygiene problem](https://en.wikipedia.org/wiki/Hygienic_macro#The_hygiene_problem) and is solved in many programming languages (such as Scheme) by hygienic macros. Hygienic macros prevent such accidental captures, but usually constrain the kinds of macros that can be written. Janet's macro system does *not* use hygienic macros as presented in Kohlbecker et al.'s 1986 paper - instead, programmer diligence is required to avoid accidental captures.

Janet provides a general solution to this problem in terms of the `(gensym)` function, which returns a symbol which is guaranteed to be unique and not collide with any symbols defined previously. We can define our macro once more for a fully correct macro.

``` janet
(defmacro max3
 "Get the max of two values."
 [x y]
 (def $x (gensym))
 (def $y (gensym))
 ~(let [,$x ,x
        ,$y ,y]
    (if (> ,$x ,$y) ,$x ,$y)))
```

Since it is quite common to create several gensyms for use inside a macro body, Janet provides a macro `with-syms` to make this definition a bit terser.

``` janet
(defmacro max4
 "Get the max of two values."
 [x y]
 (with-syms [$x $y]
   ~(let [,$x ,x
          ,$y ,y]
      (if (> ,$x ,$y) ,$x ,$y))))
```

As you can see, macros are very powerful but are also prone to subtle bugs. You must remember that at their core, macros are just functions that output code, and the code that they return must work in many contexts! Many times a function will suffice and be more useful than a macro, as functions can be more easily passed around and used as first class values.

# Destructuring

Janet uses the `get` function to retrieve values from inside data structures. In many cases, however, you do not need the `get` function at all. Janet supports destructuring, which means both the `def` and `var` special forms can extract values from inside structures themselves.

``` janet
# Without destructuring, we might do
(def my-array @[:mary :had :a :little :lamb])
(def lamb (get my-array 4))
(print lamb) # Prints :lamb

# Now, with destructuring,
(def [_ _ _ _ lamb] my-array)
(print lamb) # Again, prints :lamb

# You can also collect trailing destructured values into a "more"
# tuple, though note that it copies, and so may be costly.
(def [p q & more] my-array)
(print p) # :mary
(print q) # :had
(pp more) # (:a :little :lamb)

# Destructuring works with tables as well
(def person @{:name "Bob Dylan" :age 77})
(def
  {:name person-name
   :age person-age} person)
(print person-name) # Prints "Bob Dylan"
(print person-age)  # Prints 77
```

Destructuring works in many places in Janet, including `let` expressions, function parameters, and `var`. It is a useful shorthand for extracting values from data structures and is the recommended way to get values out of small structures.

# Data Structures

Once you have a handle on functions and the primitive value types, you may be wondering how to work with collections of things. Janet has a small number of core data structure types that are very versatile. Arrays, tuples, tables, structs, buffers, and strings (as well as symbols and keywords) are the main built-in data structure types. These data structures can be arranged in a useful table describing their relationship to each other.

  Interface    Mutable   Immutable
  ------------ --------- --------------------------
  Indexed      Array     Tuple
  Dictionary   Table     Struct
  Bytes        Buffer    String (Symbol, Keyword)

Indexed types are linear lists of elements than can be accessed in constant time via an integer index. Indexed types are backed by a single chunk of memory for fast access, and are indexed from 0 as in C.

Dictionary types associate keys with values. The difference between dictionaries and indexed types is that dictionaries are not limited to integer keys. They are backed by a hash table and also offer constant time lookup (and insertion for the mutable case).

Finally, the bytes type or byte sequence is a type that contains a sequence of bytes. A bytes value or byteseq associates integer keys (the indices) with integer values between 0 and 255 (the byte values). In this way, they behave much like arrays and tuples. However, one cannot put non-integer values into a byteseq.

The table below summarizes the big-O complexity of various operations and other information of the built-in data structures. All primitive operations on data structures will run in constant time regardless of the number of items in the data structure.

  Data Structure          Access   Insert/Append   Delete   Space Complexity   Mutable
  ----------------------- -------- --------------- -------- ------------------ ---------
  Array \*                O(1)     O(1)            O(1)     O(n)               Yes
  Tuple                   O(1)     \-              \-       O(n)               No
  Table                   O(1)     O(1)            O(1)     O(n)               Yes
  Struct                  O(1)     \-              \-       O(n)               No
  Buffer                  O(1)     O(1)            O(1)     O(n)               Yes
  String/Keyword/Symbol   \-       \-              \-       O(n)               No

\*: Append and delete for an array correspond to `array/push` and `array/pop`. Removing or inserting elements at an arbitrary index will run in `O(n)` time where `n` is the number of elements in the array.

``` janet
(def my-tuple [1 2 3])
(def another-tuple (tuple 1 2 3))

(def my-array @[1 2 3])
(def another-array (array 1 2 3))

(def my-struct
  {:key "value"
   :key2 "another"
   1 2
   4 3})
(def another-struct (struct :a 1 :b 2))

(def my-table
  @{:a :b
    :c :d
    :A :qwerty})
(def another-table (table 1 2 3 4))

(def my-buffer @"thisismutable")
(def my-buffer2 @``This is also mutable``)
```

To read the values in a data structure, use the `get` or `in` functions. The first parameter is the data structure itself, and the second parameter is the key. An optional third parameter can be used to specify a default if the value is not found.

``` janet
(get @[:a :b :c] 2) # -> :c
(in @[:a :b :c] 2) # -> :c

(get (tuple "a" "b" "c") 1) # -> "b"

(get @{:a 1} :a) # -> 1
(get {:a 1} :a) # -> 1
(in {:a 1} :a) # -> 1

# default values returned as :c was not found
(get {:a :b} :c :d) # -> :d
(in {:a :b} :c :d) # -> :d

(get @"hello, world" 1) # -> 101
(get "hello, world" 1) # -> 101
(in "hello, world" 1) # -> 101
```

The `in` function (added in v1.5.0) for tables and structs behaves identically to `get`. However, for indexed and bytes types, the `in` function will throw errors on bad keys, so to better detect errors, prefer `in` for these.

``` janet
# nil returned as the key was not found
(get @[:a :b :c] 3) # -> nil

# errors since the key is out of bounds (> 2)
(in @[:a :b :c] 3)
```

To update a mutable data structure, use the `put` function. It takes 3 arguments, the data structure, the key, and the value, and returns the data structure. The allowed types of keys and values depend on the data structure passed in.

``` janet
(put @[] 3 :a) # -> @[nil nil nil :a]

(put @{} :key "value") # -> @{:key "value"}

(put @"" 3 97) # -> @"\0\0\0a"
```

Note that for arrays and buffers, putting an index that is outside the length of the data structure will extend the data structure and fill it with `nil`s in the case of an array, or `0`s in the case of a buffer.

The last generic function for all data structures is the `length` function. It returns the number of values in a data structure. In the case of a dictionary type, this is also the same as the number of keys.

## Copying

Copying of indexed and dictionary types involves "shallow" copying by default. This means that any references to contained indexed or dictionary types are copied instead of the content being recursively duplicated. This is both for efficiency reasons and because it's not always obvious or well-defined as to how copying should occur.

One way to copy arrays is via the `array/slice` function.

``` janet
(def arr @[:a :b])
(def arr1 @[:x arr])
(def arr2 (array/slice arr1))

# change inner array content
(array/push arr :c)

arr # -> @[:a :b :c]

# arr1 and arr2 both "contain" arr
arr1 # -> @[:x @[:a :b :c]]
arr2 # -> @[:x @[:a :b :c]]
```

Tables may be copied via the `table/clone` function.

``` janet
(def arr @[:a :b])
(def tab1 @{:x arr})
(def tab2 (table/clone tab1))

# change array content
(array/push arr :c)

arr # -> @[:a :b :c]

# tab1 and tab2 both "contain" arr
tab1 # -> @{:x @[:a :b :c]}
tab2 # -> @{:x @[:a :c :c]}
```

For simple cases, recursive or "deep" copies can be made by applying the `marshal` and `unmarshal` functions.

``` janet
(def arr @[:a :b])
(def tab1 @{:x arr})
(def tab2 (unmarshal (marshal tab1)))

# change array content
(array/push arr :c)

arr # -> @[:a :b :c]

# tab1 "contains" arr, tab2 has "replica" of old arr
tab1 # -> @{:x @[:a :b :c]}
tab2 # -> @{:x @[:a :b]}
```

## Buffers

Buffers in Janet are the mutable version of strings. Since strings in Janet can hold any sequence of bytes, including zeros, buffers share this same property and can be used to hold any arbitrary memory, which makes them very simple but versatile data structures. They can be used to accumulate small strings into a large string, to implement a bitset, or to represent sound or images in a program.

### Creating buffers

A buffer literal looks like a string literal, but prefixed with an at symbol `@`.

``` janet
(def my-buf @"This is a buffer.")

(defn make-buffer
 "Creates a buffer"
 []
 @"a new buffer")

(make-buffer) # -> @"a new buffer"
(= (make-buffer) (make-buffer)) # -> false
# All buffers are unique - buffers are equal only to themselves.
```

### Getting bytes from a buffer

To get bytes from a buffer, use the `get` function that works on all built-in data structures. Bytes in a buffer are indexed from 0, and each byte is considered an integer from 0 to 255.

``` janet
(def buf @"abcd")

(get buf 0) # -> 97
(0 buf) # -> 97

# Use destructuring to print 4
# bytes of a buffer.
(let [[b1 b2 b3 b4] buf]
 (print b1)
 (print b2)
 (print b3)
 (print b4))
```

One can also use the `string/slice` or `buffer/slice` functions to get sub strings (or sub buffers) from inside any sequence of bytes.

``` janet
(def buf @"abcdefg")
(def buf1 (buffer/slice buf)) # -> @"abcdefg", but a different buffer
(def buf2 (buffer/slice buf 2)) # -> @"cdefg"
(def buf3 (buffer/slice buf 2 -2)) # -> @"cdef"

# string/slice works the same way, but returns strings.
```

### Setting bytes in a buffer

Buffers are mutable, meaning we can add bytes or change bytes in an already created buffer. Use the `put` function to set individual bytes in a buffer at a given byte index. Buffers will be expanded as needed if an index out of the range provided.

``` janet
(def b @"")
(put b 0 97) #-> @"a"
(put b 10 97) #-> @"a\0\0\0\0\0\0\0\0\0a"
```

The `set` special form also works for setting bytes in a buffer.

``` janet
(def b @"")
(set (b 0) 97) #-> 97
(set (b 10) 97) #-> 97
```

The main difference between `set` and `put` is that `set` will return the byte value, whereas `put` will return the buffer value.

### Pushing bytes to a buffer

There are also many functions to push data into a buffer. Since buffers are commonly used to accumulate data, there are a variety of functions for pushing data into a buffer.

-   `buffer/push`
-   `buffer/push-at`
-   `buffer/push-byte`
-   `buffer/push-word`
-   `buffer/push-string`

See the documentation for these functions in the Buffer API.

## Arrays

Arrays are a fundamental datatype in Janet. Arrays are values that contain a sequence of other values, indexed from 0. Arrays are also mutable, meaning that values can be added or removed in place. Many functions in the Janet core library will also create arrays, such as `map`, `filter`, and `interpose`.

### Array length

The length of an array is the number of elements in the array. The last element of the array is therefore at index length - 1. To get the length of an array, use the `(length x)` function.

### Creating arrays

There are many ways to create arrays in Janet, but the easiest is the array literal.

``` janet
(def my-array @[1 2 3 "four"])
(def my-array2 @(1 2 3 "four"))
```

An array literal begins with an at symbol, `@`, followed by square brackets or parentheses with 0 or more values inside.

To create an empty array that you will fill later, use the `(array/new capacity)` function. This creates an array with a reserved capacity for a number of elements. This means that appending elements to the array will not re-allocate the memory in the array. Using an empty array literal would not pre-allocate any space, so the resulting operation would be less efficient.

``` janet
(def arr (array/new 4))
arr # -> @[]
(put arr 0 :one)
(put arr 1 :two)
(put arr 2 :three)
(put arr 3 :four)
arr # -> @[:one :two :three :four]
```

### Getting values

Arrays are not of much use without being able to get and set values inside them. To get values from an array, use the `in` or `get` function. `in` will require an index within bounds and will throw an error otherwise. `get` takes an index and an optional default value. If the index is out of bounds it will return `nil` or the given default value.

``` janet
(def arr @[:a :b :c :d])
(in arr 1) # -> :b
(get arr 1) # -> :b
(get arr 100) # -> nil
(get arr 100 :default) # -> :default
```

Instead of `in` you can also use the array as a function with the index as an argument or call the index as a function with the array as the first argument.

``` janet
(arr 2) # -> :c
(0 arr) # -> :a
```

Note that a non-integer key will throw an error when using `in`.

### Setting values

To set values in an array, use either the `put` function or the `set` special. The `put` function is a function that allows putting values in any associative data structure. This means that it can associate keys with values for arrays, tables, and buffers. If an index is given that is past the end of the array, the array is first padded with `nil`s so that it is large enough to accommodate the new element.

``` janet
(def arr @[])
(put arr 0 :hello) # -> @[:hello]
(put arr 2 :hello) # -> @[:hello nil :hello]

(set (arr 0) :hi) # -> :hi
arr # -> @[:hi nil :hello]
```

The syntax for the `set` special is slightly different, as it is meant to mirror the syntax for getting an element out of a data structure. Another difference is that while `put` returns the data structure, `set` evaluates to the new value.

### Using an array as a stack

Arrays can also be used for implementing efficient stacks. The Janet core library provides three functions that can be used to treat an array as a stack.

-   `(array/push stack value)`
-   `(array/pop stack)`
-   `(array/peek stack)`

#### `(array/push stack value)`

Appends a value to the end of the array and returns the array.

#### `(array/pop stack)`

Removes the last value from stack and returns it. If the array is empty, returns `nil`.

#### `(array/peek stack)`

Returns the last element in stack but does not remove it. Returns `nil` if the stack is empty.

### More array functions

There are several more functions in the `array/` namespace and many more functions that create or manipulate arrays in the core library. A short list of the author's favorites are below:

-   `array/slice`
-   `map`
-   `filter`
-   `interpose`
-   `frequencies`

For documentation on these functions, use the `doc` macro in the REPL or consult the Array API.

## Tables

The table is one of the most flexible data structures in Janet and is modeled after the associative array or dictionary. Values are put into a table with a key, and can be looked up later with the same key. Tables are implemented with an underlying open hash table, so they are quite fast and cache friendly.

Any Janet value except `nil` and `math/nan` can be a key or a value in a Janet table, and a single Janet table can have any mixture of types as keys and values.

### Creating tables

The easiest way to create a table is via a table literal.

``` janet
(def my-tab @{
 :key1 1
 "hello" "world!"
 1 2
 '(1 0) @{:another :table}})
```

Another way to create a table is via the `table` function. This has the advantage that `table` is an ordinary function that can be passed around like any other. For most cases, a table literal should be preferred.

``` janet
(def my-tab (table
             :key1 1
             "hello" "world!"
             1 2
             '(1 0) @{:another :table}))
```

### Getting and setting values

Like other data structures in Janet, values in a table can be retrieved with the `get` function, and new values in a table can be added via the `put` function or the `set` special. Inserting a value of `nil` into a table removes the key from the table. This means tables cannot contain `nil` values.

``` janet
(def t @{})

(get t :key) #-> nil

(put t :key "hello")
(get t :key) #-> "hello")

(set (t :cheese) :cake)
(get t :cheese) #-> :cake

# Tables can be called as functions
# that look up the argument
(t :cheese) #-> :cake
```

### Prototypes

All tables can have a prototype, a parent table that is checked when a key is not found in the first table. By default, tables have no prototype. Prototypes are a flexible mechanism that, among other things, can be used to implement inheritance in Janet. Read more in the documentation for prototypes.

### Useful functions for tables

The Janet core library has many useful functions for manipulating tables. Below is a non-exhaustive list.

-   `frequencies`
-   `keys`
-   `kvs`
-   `length`
-   `merge-into`
-   `merge`
-   `pairs`
-   `post-walk`
-   `pre-walk`
-   `table/getproto`
-   `table/setproto`
-   `update`
-   `values`
-   `walk`
-   `zipcoll`

See the Table API documentation for table-specific functions.

## Structs

Structs are immutable data structures that map keys to values. They are semantically similar to tables, but are immutable. They also can be used as keys in tables and other structs, and follow expected equality semantics. Like tables, they are backed by an efficient, native hash table.

To create a struct, you may use a struct literal or the `struct` function.

``` janet
(def my-struct {:key1 2
                :key2 4})

(def my-struct2 (struct
                 :key1 2
                 :key2 4))

# Structs with identical contents are equal
(= my-struct my-struct2) #-> true
```

As with other data structures, you may retrieve values in a struct via the `get` function, or call the struct as a function. Since structs are immutable, you cannot add key-value pairs

``` janet
(def st {:a 1 :b 2})

(get st :a) #-> 1
(st :b) #-> 2
```

### Converting a table to a struct

A table can be converted to a struct via the `table/to-struct` function. This is useful for efficiently creating a struct by first incrementally putting key-value pairs in a table.

``` janet
(def accum @{})
(for i 0 100
 (put accum (string i) i))
(def my-struct (table/to-struct accum))
```

### Using structs as keys

Because a struct is equal to any struct with the same contents, structs make useful keys for tables or other structs. For example, we can use structs to represent Cartesian points and keep a mapping from points to other values.

``` janet
(def points @{
 {:x 10 :y 12} "A"
 {:x 12 :y 10} "B"
 {:x 0 :y 0}   "C"})

(defn get-item
  "Get item at a specific point"
  [x y]
  (points {:x x :y y}))

(get-item 10 12) # -> "A"
(get-item 0 0) # -> "C"
(get-item 5 5) # -> nil
```

## Tuples

Tuples are immutable, sequential types that are similar to arrays. They are represented in source code with either parentheses or brackets surrounding their items. Note that Janet differs from traditional Lisps here, which commonly use the term "lists" to describe forms wrapped in parentheses. Like all data structures, tuple contents can be retrieved with the `get` function and their length retrieved with the `length` function.

The two most common ways to create a tuple are using the literal form with bracket characters `[]` or calling the `tuple` function directly.

``` janet
# Four ways to create the same tuple:

(def mytup1 [1 2 3 4])       # using bracket literals
(def mytup2 (tuple 1 2 3 4)) # using the (tuple) function

# the quote prevents form evaluation and returns the tuple directly
(def mytup3 '(1 2 3 4))

# quasiquote works similarly to quote, but allows for some
# forms to be evaluated inside via the , character
(def mytup4 ~(1 2 3 ,(+ 2 2)))

# these all result in the same tuple:
(assert (= mytup1 mytup2 mytup3 mytup4)) # true
```

### As table keys

Tuples can be used as table keys because two tuples with the same contents are considered equal:

``` janet
(def points @{[0 0] "A"
              [1 3] "B"
              [7 5] "C"})

(get points [0 0])       # "A"
(get points (tuple 0 0)) # "A"
(get points [1 3])       # "B"
(get points [8 5])       # nil (ie: not found)
```

### Sorting tuples

Tuples can also be used to sort items. When sorting tuples via the `<` or `>` comparators, the first elements are compared first. If those elements are equal, we move on to the second element, then the third, and so on. We could use this property of tuples to sort all kind of data, or sort one array by the contents of another array.

``` janet
(def inventory [
 ["ermie" 1]
 ["banana" 18]
 ["cat" 5]
 ["dog" 3]
 ["flamingo" 23]
 ["apple" 2]])

(def sorted-inventory (sorted inventory))

(each [item n] sorted-inventory (print item ": " n))
# apple: 2
# banana: 18
# cat: 5
# dog: 3
# ermie: 1
# flamingo: 23
```

### Bracketed tuples

Under the hood, there are two kinds of tuples: normal (aka paren or non-bracketed), and bracketed ones.

``` janet
# bracket tuples
(def b-1 (tuple/brackets 1 2 3))
(def b-2 '[1 2 3])

# paren tuples
(def p-1 (tuple 1 2 3))
(def p-2 '(1 2 3))

# tuple/type can distinguish between tuples
(tuple/type b-1) # -> :brackets
(tuple/type b-2) # -> :brackets

(tuple/type p-1) # -> :parens
(tuple/type p-2) # -> :parens
```

The compiler interprets bracket tuples as a tuple constructor rather than a function call.

``` janet
# create a function object that returns a tuple
(def c-1 (compile (tuple/brackets 1 2 3)))

# create and return a (paren) tuple with elements 1, 2 and 3
(c-2) # -> (1 2 3)

# create a function object with a call to +
(def c-2 (compile (tuple '+ 1 2 3)))

# call the function named by + with 1, 2 and 3 as arguments
(c-2) # -> 6
```

Considering that functions evaluate their arguments and the tuple literal (`[]`) evaluates to a normal (paren) tuple, the behavior of `tuple/type` can be surprising. It's best to use it with quoted values.

``` janet
(tuple/type [1 2 3])  # -> :parens

(tuple/type '(1 2 3)) # -> :parens
(tuple/type '[1 2 3]) # -> :brackets

(eval-string "[1 2 3]")  # -> (1 2 3)
(eval-string "'[1 2 3]") # -> [1 2 3]
```

When printed via `pp`, bracket tuples are printed with square brackets instead of parentheses.

``` janet
(pp (tuple/brackets 1 2 3))
# [1 2 3]

(pp (tuple 1 2 3))
# (1 2 3)

# this can be surprising
(pp [1 2 3])
# (1 2 3)
```

Bracket and paren tuples with the same contents are not `=`, but are `deep=`.

``` janet
(=     '() '[]) # -> false
(deep= '() '[]) # -> true

(=     '(1 2 3) '[1 2 3]) # -> false
(deep= '(1 2 3) '[1 2 3]) # -> true
```

In all other ways, bracketed tuples behave identically to normal tuples.

You should use bracketed tuples only in code that will be evaluated later (for example in macros).

### More functions

Most functions in the core library that work on arrays also work on tuples, or have an analogous function for tuples. See the Tuple API for a list of functions that operate on tuples.

# Fiber Overview

Janet has support for single-core asynchronous programming via coroutines or fibers. Fibers allow a process to stop and resume execution later, essentially enabling multiple returns from a function. This allows many patterns such as schedules, generators, iterators, live debugging, and robust error handling. Janet's error handling is actually built on top of fibers (when an error is thrown, control is returned to the parent fiber).

A temporary return from a fiber is called a yield, and can be invoked with the `yield` function. To resume a fiber that has been yielded, use the `resume` function.

When `resume` is called on a fiber, it will only return when that fiber either returns, yields, throws an error, or otherwise emits a signal. In all of these cases a value is produced and this is called the fiber's last value (as in "most recent"). The fiber's last value can be obtained via the function, `fiber/last-value`. This function takes a fiber as its sole argument. If a fiber has never been resumed, `fiber/last-value` will return \`nil\`.

Different from traditional coroutines, Janet's fibers implement a signaling mechanism, which is used to distinguish between different kinds of returns. When a fiber yields or throws an error, control is returned to the calling fiber. The parent fiber must then check what kind of state the fiber is in to differentiate among errors, return values, and user-defined signals. This state is referred to as the status of a fiber and can be checked using the `fiber/status` function. This function takes a fiber as its sole argument.

To create a fiber, use the `fiber/new` function. The fiber constructor takes one or two arguments. The first argument (required) is the function that the fiber will execute. This function must accept an arity of zero. The next argument (optional) is a collection of flags checking what kinds of signals to trap and return via `resume`. This is useful so the programmer does not need to handle all of the different kinds of signals from a fiber. Any untrapped signals are simply propagated to the previous calling fiber.

Note that the terms "block", "mask", and "capture" are sometimes used to refer to the "trapping" of signals.

``` janet
(def f (fiber/new (fn []
                    (yield 1)
                    (yield 2)
                    (yield 3)
                    (yield 4)
                    5)))

# Get the status of the fiber (:dead, :new, :pending, etc. see the
#                              fiber/status docstring for further details)
(fiber/status f) # -> :new
(fiber/last-value f) # -> fiber hasn't been resumed yet, so returns nil

(resume f) # -> 1
(fiber/last-value f) # -> 1 (again)
(resume f) # -> 2
(resume f) # -> 3
(resume f) # -> 4
(fiber/status f) # -> :pending
(resume f) # -> 5
(fiber/status f) # -> :dead
(resume f) # -> throws an error because the fiber is dead
```

## Using fibers to capture errors

Besides being used as coroutines, fibers can be used to implement error handling (i.e. exceptions).

``` janet
(defn my-function-that-errors []
  (print "start function")
  (error "oops!")
  (print "never gets here"))

# Use the :e flag to only trap errors.
(def f (fiber/new my-function-that-errors :e))
(def result (resume f))
(if (= (fiber/status f) :error)
  (print "result contains the error")
  (print "result contains the good result"))
```

Since code like the above is rather verbose, Janet provides a `try` macro which is similar to try/catch in other languages. It wraps the body in a new fiber, `resume`s the fiber, and then checks the result. If the fiber has errored, an error clause is evaluated.

``` janet
(try
  (error 1)
  ([err] (print "got error: " err)))
# evaluates to nil and prints "got error: 1"

(try
  (+ 1 2 3)
  ([err] (print "oops")))
# evaluates to 6 - no error thrown
```

The `signal` function can be used to raise a particular signal. The function's first argument, `what`, specifies the signal, while the second argument, `x`, is an arbitrary payload value.

``` janet
(try
  (signal :error 1)
  ([err] (print "got error: " err)))
# evaluates to nil and prints "got error: 1"

(defer (pp :hey)
  (signal :user4 :hello)
  (pp :unreached))
# only prints :hey
```

## Lazy evaluation

Janet's core functions are eagerly evaluated. For lazily evaluated generator functions see the spork/generators module.

## Error Handling

One of the main uses of fibers is to encapsulate and handle errors. Janet offers no direct try/catch mechanism like some languages, and instead builds error handling on top of fibers. When a function throws an error, Janet creates a signal and throws that signal in the current fiber. The signal will be propagated up the chain of active fibers until it hits a fiber that is ready to handle the error signal. This fiber will trap the signal and return the error from the last call to `resume`.

``` janet
(defn block
  []
  (print "inside block...")
  (error "oops"))

# Pass the :e flag to trap errors (and only errors).
# All other signals will be propagated up the fiber stack.
(def f (fiber/new block :e))

# Get result of resuming the fiber in res.
# Because the fiber f traps only errors, we know
# that after resume returns, f either exited normally
# (has status :dead), or threw an error (has status :error)
(def res (resume f))

(if (= (fiber/status f) :error)
  (print "caught error: " res)
  (print "value returned: " res))
```

### Two error-handling forms built on fibers

#### `try`

Janet provides a simple macro `try` to make error-handling a bit easier in the common case. `try` performs the function of a traditional try/catch block; it will execute its body and, if any error is raised, optionally bind the error and the raising fiber in its second clause.

``` janet
(try
  (do
    (print "inside block...")
    (error "oops")
    (print "will never get here"))
  ([err fib]
    # err and (fiber/last-value fib) are the same here
    (print "caught error: " err)
    (print "fib's last-value: " (fiber/last-value fib))
    # returns the status of fib, in this case, :error
    (fiber/status fib)))
```

Note that in the above example, the caught `err` and \`fib\`'s last-value are the same, i.e. "oops".

#### `protect`

Janet also provides the `protect` macro for a slightly different flavor of error-handling, converting caught errors into further expressions.

``` janet
(protect
  (if (> (math/random) 0.42)
    (error "Good luck")
    "Bad luck"))
```

## Dynamic Bindings

There are situations where the programmer would like to thread a parameter through multiple function calls, without passing that argument to every function explicitly. This can make code more concise, easier to read, and easier to extend. Dynamic bindings are a mechanism that provides this in a safe and easy to use way. This is in contrast to lexically-scoped bindings, which are usually superior to dynamically-scoped bindings in terms of clarity, composability, and performance. However, dynamic scoping can be used to great effect for implicit contexts, configuration, and testing. Janet supports dynamic scoping as of version 0.5.0 on a per-fiber basis — each fiber contains an environment table that can be queried for values. Using table prototypes, we can easily emulate dynamic scoping.

### Setting a value

To set a dynamic binding, use the `setdyn` function.

``` janet
# Sets a dynamic binding :my-var to 10 in the current fiber.
(setdyn :my-var 10)
```

### Getting a value

To get a dynamically-scoped binding, use the `dyn` function.

``` janet
(dyn :my-var) # returns nil
(setdyn :my-var 10)
(dyn :my-var) # returns 10
```

### Creating a dynamic scope

Now that we can get and set dynamic bindings, we need to know how to create dynamic scopes themselves. To do this, we can create a new fiber and then use `fiber/setenv` to set the dynamic environment of the fiber. To inherit from the current environment, we set the prototype of the new environment table to the current environment table.

Below, we set the dynamic binding `:pretty-format` to configure the pretty print function `pp`.

``` janet
# Body of our new fiber
(defn myblock
 []
 (pp [1 2 3]))

# The current env
(def curr-env (fiber/getenv (fiber/current)))

# The dynamic bindings we want to use
(def my-env @{:pretty-format "Inside myblock: %.20P"})

# Set up a new fiber
(def f (fiber/new myblock))
(fiber/setenv f (table/setproto my-env curr-env))

# Run the code
(pp [1 2 3]) # prints "(1 2 3)"
(resume f) # prints "Inside myblock: (1 2 3)"
(pp [1 2 3]) # prints "(1 2 3)"
```

This is verbose so the core library provides a macro, `with-dyns`, that makes it much clearer in the common case.

``` janet
(pp [1 2 3]) # prints "(1 2 3)"
# prints "Inside with-dyns: (1 2 3)"
(with-dyns [:pretty-format "Inside with-dyns: %.20P"]
  (pp [1 2 3]))
(pp [1 2 3]) # prints "(1 2 3)"
```

### When to use dynamic bindings

Dynamic bindings should be used when you want to pass around an implicit, global context, especially when you want to automatically reset the context if an error is raised. Since a dynamic binding is tied to the current fiber, when a fiber exits the context is automatically unset. This is much easier and often more efficient than manually trying to detect errors and unset the context. Consider the following example code, written once with a global var and once with a dynamic binding.

#### Using a global var

``` janet
(var *my-binding* 10)

(defn may-error
 "A function that may error."
 []
 (if (> (math/random) *my-binding*) (error "uh oh")))

(defn do-with-value
 "Set *my-binding* to a value and run may-error."
 [x]
 (def oldx *my-binding*)
 (set *my-binding* x)
 (may-error)
 (set *my-binding* oldx))
```

This example is a bit verbose, but most importantly it fails to reset `*my-binding*` if an error is thrown. We could fix this with a `try`, but even that may have subtle bugs if the fiber yields but is never resumed. However, there is a better solution with dynamic bindings.

#### Using a dynamic binding

``` janet
(defn may-error
 "A function that may error."
 []
 (if (> (math/random) (dyn :my-binding)) (error "uh oh")))

(defn do-with-value
 [x]
 (with-dyns [:my-binding x]
   (may-error)))
```

This looks much cleaner, thanks to a macro, but is also correct in handling errors and any other signal that a fiber may emit. In general, prefer dynamic bindings over global vars. Global vars are mainly useful for scripts or truly program-global configuration.

### Advanced use cases

Dynamic bindings work by a table associated with each fiber, called the fiber environment (often "env" for short). This table can be accessed by all functions in the fiber, so it serves as place to store implicit context. During compilation, this table also contains top-level bindings available for use, and is what is returned from a `(require ...)` expression.

With this in mind, there is no requirement that the first argument to `(setdyn name value)` and `(dyn name)` be keywords. These functions can be used to quickly put values in and get values from the current environment. As such, these can be used for getting metadata for a given symbol.

``` janet
(dyn 'pp) # -> prints all metadata in the current environment for pp.
(setdyn 'pp nil) # -> will not work, as 'pp is defined in the current environments prototype table.
(setdyn 'pp @{}) # -> will define 'pp as nil.
(def a 10)
(setdyn 'a nil) # -> will remove the binding to 'a in the current environment.
```

Macros can modify this table to do things that are otherwise not possible in a macro.

``` janet
(defmacro make-defs
  "Add many defs at the top level, binding them to random numbers determined at compile time."
  [x]
  (each name ['a 'b 'c 'd 'e 'f 'g]
    (setdyn name @{:value (math/random)}))
  nil)
```

# Modules

As programs grow, they should be broken into smaller pieces for maintainability. Janet has the concept of modules to this end. A module is a collection of bindings and its associated environment. By default, modules correspond one-to-one with source files in Janet, although you may override this and structure modules however you like.

## Installing a module

Using `jpm`, the `path` module can be installed like so from the command line:

    sudo jpm install https://github.com/janet-lang/path.git

The use of `sudo` is not required in some setups, but is often needed for a global install on POSIX systems. You can pass in a git repository URL to the `install` command, and `jpm` will install that package globally on your system.

If you are not using `jpm`, you can place the file `path.janet` from the repository in your current directory, and Janet will be able to import it as well. However, for more complicated packages or packages containing native C extensions, `jpm` will usually be much easier.

## Importing a module

To use a module, the best way is to use the `(import)` macro, which looks for a module with the given name on your system and imports its symbols into the current environment, usually prefixed with the name of the module.

``` janet
(import path)

(path/join (os/cwd) "temp")
```

Once `path` is imported, all of its symbols are available to the host program, but prefixed with `path/`. To import the symbols with a custom prefix or without any prefix, use the `:prefix` argument to the `import` macro.

``` janet
(import path :prefix "")

(join (os/cwd) "temp")
```

You may also use the `:as` argument to specify the prefix in a more natural way.

``` janet
(import path :as p)

(p/join (os/cwd) "temp")
```

By default, the following files will be searched for in order for `(import foo)`:

\* `foo.jimage` \* `foo.janet` \* `foo/init.janet` \* `foo.<native-extension>`

where `<native-extension>` is the file extension for shared objects / libraries for the current platform (e.g. \`dll\` for Windows, \`dylib\` for macos, and \`so\` for other unix-likes). This is a "first-match wins" arrangement so at most one file will be imported.

## Custom loaders (`module/paths` and `module/loaders`)

The `module/paths` and `module/loaders` data structures determine how Janet will load a given module name. `module/paths` is a list of patterns and methods to use to try and find a given module. The entries in `module/paths` will be checked in order, as it is possible that multiple entries could match. If a module name matches a pattern (which usually means that some file exists), then we use the corresponding loader in `module/loaders` to evaluate that file, source code, URL, or whatever else we want to derive from the module name. The resulting value, usually an environment table, is then cached so that it can be reused later without evaluating a module twice.

By modifying `module/paths` and `module/loaders`, you can create custom module schemes, handlers for file extensions, or even your own module system. It is recommended to not modify existing entries in `module/paths` or `module/loader`, and simply add to the existing entries. This is rather advanced usage, but can be incredibly useful in creating DSLs that feel native to Janet.

### `module/paths`

This is an array of file paths to search for modules in the file system. Each element in this array is a tuple `[path type predicate]`, where `path` is a templated file path, which determines what path corresponds to a module name, and where `type` is the loading method used to load the module. `type` can be one of `:native`, `:source`, `:image`, or any key in the `module/loaders` table.

`predicate` is an optional function or file extension used to further filter whether or not a module name should match. It's mainly useful when `path` is a string and you want to further refine the pattern.

`path` can also be a function that checks if a module name matches. If the module name matches, the function should return a string that will be used as the main identifier for the module. Most of the time, this should be the absolute path to the module, but it can be any unique key that identifies the module such as an absolute URL. It is this key that is used to determine if a module has been loaded already. This mechanism lets `./mymod` and `mymod` refer to the same module even though they are different names passed to `import`.

### `module/loaders`

Once a primary module identifier and module type has been chosen, Janet's import machinery (defined mostly in `require` and `module/find`) will use the appropriate loader from `module/loaders` to get an environment table. Each loader in the table is just a function that takes the primary module identifier (usually an absolute path to the module) as well as optionally any other arguments passed to `require` or `import`, and returns the environment table. For example, the `:source` type is a thin wrapper around `dofile`, the `:image` type is a wrapper around `load-image`, and the `:native` type is a wrapper around `native`.

### URL loader example

An example from `examples/urlloader.janet` in the source repository shows how a loader can be a wrapper around curl and `dofile` to load source files from HTTP URLs. To use it, simply evaluate this file somewhere in your program before you require code from a URL. Don't use this as-is in production code, because if `url` contains spaces in `load-url`, the module will not load correctly. A more robust solution would quote the URL.

``` janet
(defn- load-url
  [url args]
  (def p (os/spawn ["curl" url "-s"] :p {:out :pipe}))
  (def res (dofile (p :out) :source url ;args))
  (:wait p)
  res)

(defn- check-http-url
  [path]
  (if (or (string/has-prefix? "http://" path)
          (string/has-prefix? "https://" path))
    path))

# Add the module loader and path tuple to right places
(array/push module/paths [check-http-url :janet-http])
(put module/loaders :janet-http load-url)
```

## Relative imports

You can include files relative to the current file by prefixing the module name with `./`. For example, suppose you have a file tree that is structured like so:

    mymod/
      init.janet
      deps/
        dep1.janet
        dep2.janet

With the above structure, `init.janet` can import `dep1` and `dep2` with relative imports. This is robust because the entire `mymod/` directory can be installed without any chance that `dep1` and `dep2` will overwrite other files, or that `init.janet` will accidentally import a different file named `dep1.janet` or `dep2.janet`. `mymod` can even be a sub-directory in another Janet source tree and work as expected.

init.janet

``` janet
(import ./deps/dep1 :as dep1)
(import ./deps/dep2 :as dep2)

...
```

Note that relative imports are relative to the current file, not to the working directory. For that behavior, see the section on working directory imports.

### Pre-loaded Modules

An easy way to bypass the import system and create custom modules is to manually add modules into `module/cache`.

``` janet
(put module/cache "mymod" (dofile "localfile.janet"))
# The module defined by localfile.janet can now be
# imported with (import mymod)
```

This is not recommended except in a few circumstances where a module needs to be loaded at runtime but doesn't exist on disk, such as if a program were compiled into a standalone executable. A pattern to allow this in a standalone executable built with `jpm` is as follows:

``` janet
(def mod1 (require "./localfile"))

(defn main [& args]
  (put module/cache "mod1" mod1)
  # now calls to (import mod1) at runtime will succeed.
  (import mod1))
```

### Working Directory Imports

Starting in 1.14.1, Janet will allow imports relative to the current working directory. This is very useful in scripting circumstances where source code must be loaded at runtime. This can be done with the function `dofile`, but it can also be done with the default import system.

To import a file relative to the working directory, prefix the import path with a forward slash "/".

``` janet
(import /local)
```

This will import from a file `./local.janet`, (or `./local.so`, `./local.jimage`, and so on), and prefix the imported symbols with `local/`.

### @-prefixed Imports

Starting in 1.26.0, Janet allows importing modules from custom directories more easily using the `@`-prefix in a module path.

For example, if there is a dynamic binding `:custom-modules` that is a file system path to a directory of modules, import from that directory with:

``` janet
(import @custom-modules/mymod)
```

As a special case, it is possible to import from absolute paths by prefixing an absolute path with `@`. For example, to import from `/tmp/custom-modules/mymod.janet`, express this as:

``` janet
(import @/tmp/custom-modules/mymod)
```

Note that although using absolute paths is possible and useful for testing, it is not recommended for most production use cases.

## Writing a module

Writing a module in Janet is mostly about exposing only the public functions that you want users of your module to be able to use. All top level functions defined via `defn`, macros defined via `defmacro`, constants defined via `def`, and vars defined via `var` will be exported in your module. To mark a function or binding as private to your module, you may use `defn-` or `def-` at the top level. You can also add the keyword `:private` as metadata for the binding.

Sample module:

``` janet
# Put imports and other requisite code up here

(def api-constant
  "Some constant."
  1000)

(def- private-constant
  "Not exported."
  :abc)

(var *api-var*
  "Some API var. Be careful with these, dynamic bindings may be better."
  nil)

(var *private-var* :private
  "var that is not exported."
  123)

(defn- private-fun
  "Sum three numbers."
  [x y z]
  (+ x y z))

(defn api-fun
  "Do a thing."
  [stuff]
  (+ 10 (private-fun stuff 1 2)))
```

To import our sample module given that it is stored on disk at `mymod.janet`, we could do something like the following (this also works in a REPL):

``` janet
(import mymod)

mymod/api-constant # evaluates to 1000

(mymod/api-fun 10) # evaluates to 23

mymod/*api-var* # evaluates to nil
(set mymod/*api-var* 10)
mymod/*api-var* # evaluates to 10

(mymod/private-fun 10) # will not compile
```

# Object-Oriented Programming

Although Janet is primarily a functional language, it has support for object-oriented programming as well, where objects and classes are represented by tables. Object-oriented programming can be very useful in domains that are less analytical and more about modeling, such as some simulations, GUIs, and game scripting. More specifically, Janet supports a form of object-oriented programming via prototypical inheritance, which was pioneered in the [Self](http://www.selflanguage.org/) language and is used in languages like Lua and JavaScript. Janet's implementation of object-oriented programming is designed to be simple, terse, flexible, and efficient in that order of priority.

Please see the prototypes section for more information on table prototypes.

For example:

``` janet
# Create a new object called Car with two methods, :say and :honk.
(def Car
 @{:type "Car"
   :color "gray"
   :say (fn [self msg] (print "Car says: " msg))
   :honk (fn [self] (print "beep beep! I am " (self :color) "!"))})

# Red Car inherits from Car
(def RedCar
 (table/setproto @{:color "red"} Car))

(:honk Car) # prints "beep beep! I am gray!"
(:honk RedCar) # prints "beep beep! I am red!"

# Pass more arguments
(:say Car "hello!") # prints "Car says: hello!"
```

In the above example, we could replace the method call `(:honk Car)` with `((get Car :honk) Car)`, and this is exactly what the runtime does when it sees a keyword called as a function. In any method call, the object is always passed as the first argument to the method. Since functions in Janet check that their arity is correct, make sure to include a self argument to methods, even when it is not used in the function body.

## Factory functions

Rather than constructors, creating objects in Janet can usually be done with a factory function. One can wrap the boilerplate of initializing fields and setting the table prototype using a single function to create a nice interface.

``` janet
(defn make-car
 []
 (table/setproto @{:serial-number (math/random)} Car))

(def c1 (make-car))
(def c2 (make-car))
(def c3 (make-car))

(c1 :serial-number) # 0.840188
(c2 :serial-number) # 0.394383
(c3 :serial-number) # 0.783099
```

One could also define a set of macros for creating objects with useful factory functions, methods, and properties. The core library does not currently provide such functionality, as it should be fairly simple to customize.

## Structs

In addition to tables, Structs may also be used as objects. As of Janet version 1.19.0, structs can have prototypes as well as tables, although in prior version structs could still be used as objects, just without any inheritance. The above example would work for the first object `Car`, but `RedCar` could not inherit from `Car`.

``` janet
# Create a new struct object called Car with two methods, :say and :honk.
(def Car
 {:type "Car"
  :color "gray"
  :say (fn [self msg] (print "Car says: " msg))
  :honk (fn [self] (print "beep beep! I am " (self :color) "!"))})

(:honk Car) # prints "beep beep! I am gray!"

# Pass more arguments
(:say Car "hello!") # prints "Car says: hello!"
```

To create a struct that inherits fields from another struct, we need to use the constructing function `struct/with-proto`. There is no analog to `table/setproto` for structs because they are immutable, and that goes for prototypes as well. Structs can only inherit from other structs, not tables.

``` janet
(def Car
 {:_name "Car"
  :honk (fn [self msg] (print "Car says: " msg))})

(def my-car (struct/with-proto Car :color :silver))
(:honk my-car "beep")
```

## Abstract types

While tables make good objects, Janet also strives for good interoperation with C. Many C libraries expose pseudo object-oriented interfaces to their libraries, so Janet allows methods to be added to abstract types. The built in abstract type `:core/file` can be manipulated with methods as well as the `file/` functions.

``` janet
(file/read stdin :line)

# or

(:read stdin :line)
```

# Parsing Expression Grammars

A common programming task is recognizing patterns in text, be it filtering emails from a list or extracting data from a CSV file. Programming languages and libraries usually offer a number of tools for this, including prebuilt parsers, simple operations on strings (splitting a string on commas), and regular expressions. The pre-built or custom-built parser is usually the most robust solution, but can be very complex to maintain and may not exist for many languages. String functions are not powerful enough for a large class of languages, and regular expressions can be hard to read (which characters are escaped?) and under-powered (don't parse HTML with regex!).

PEGs, or Parsing Expression Grammars, are another formalism for recognizing languages. PEGs are easier to write than a custom parser and more powerful than regular expressions. They also can produce grammars that are easily understandable and fast. PEGs can also be compiled to a bytecode format that can be reused. Janet offers the `peg` module for writing and evaluating PEGs.

Janet's `peg` module borrows syntax and ideas from both LPeg and REBOL/Red parse module. Janet has no built-in regex module because PEGs offer a superset of the functionality of regular expressions.

Below is a simple example for checking if a string is a valid IP address. Notice how the grammar is descriptive enough that you can read it even if you don't know the PEG syntax (example is translated from a [RED language blog post](https://www.red-lang.org/2013/11/041-introducing-parse.html)).

``` janet
(def ip-address
 '{:dig (range "09")
   :0-4 (range "04")
   :0-5 (range "05")
   :byte (choice
           (sequence "25" :0-5)
           (sequence "2" :0-4 :dig)
           (sequence "1" :dig :dig)
           (between 1 2 :dig))
   :main (sequence :byte "." :byte "." :byte "." :byte)})

(peg/match ip-address "0.0.0.0") # -> @[]
(peg/match ip-address "elephant") # -> nil
(peg/match ip-address "256.0.0.0") # -> nil
(peg/match ip-address "0.0.0.0more text") # -> @[]
```

## The API

The `peg` module has few functions because the complexity is exposed through the pattern syntax. Note that there is only one match function, `peg/match`. Variations on matching, such as parsing or searching, can be implemented inside patterns. PEGs can also be compiled ahead of time with `peg/compile` if a PEG will be reused many times.

### `(peg/match peg text [,start=0] & arguments)`

Match a PEG against some text. Returns an array of captured data if the text matches, or `nil` if there is no match. The caller can provide an optional `start` index to begin matching, otherwise the PEG starts on the first character of text. A PEG can either be a compiled PEG object or PEG source.

### `(peg/compile peg)`

Compiles a PEG source data structure into a new PEG. Throws an error if there are problems with the PEG code.

## Primitive patterns

Larger patterns are built up with primitive patterns, which recognize individual characters, string literals, or a given number of characters. A character in Janet is considered a byte, so PEGs will work on any string of bytes. No special meaning is given to the `0` byte, or the string terminator as in many languages.

  Pattern Signature     What it matches
  --------------------- -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  "cat" (a string)      The literal string.
  3 (an integer)        If positive, matches a number of characters, and advances that many characters. If 0, counts as an (empty string) match. If negative, matches if not that many characters and does not advance. For example, -1 will match the end of a string.
  `(range "az" "AZ")`   Matches characters in a range and advances 1 character. Multiple ranges can be combined together.
  `(set "abcd")`        Match any character in the argument string. Advances 1 character.
  `true`                Always matches. Does not advance any characters. Epsilon in NFA.
  `false`               Never matches. Does not advance any characters. Equivalent to `(! true)`.

Primitive patterns are not that useful by themselves, but can be passed to `peg/match` and `peg/compile` like any other pattern.

``` janet
(peg/match "hello" "hello") # -> @[]
(peg/match "hello" "hi") # -> nil

(peg/match 1 "hi") # -> @[]
(peg/match 1 "") # -> nil
(peg/match 0 "") # -> @[]
(peg/match -1 "") # -> @[]

(peg/match '(range "AZ") "F") # -> @[]
(peg/match '(range "AZ") "-") # -> nil

(peg/match '(set "AZ") "F") # -> nil
(peg/match '(set "ABCDEFGHIJKLMNOPQRSTUVWXYZ") "F") # -> @[]

(peg/match true "smile") # -> @[]

(peg/match false "wink") # -> nil
```

## Combining patterns

These primitive patterns can be combined with several combinators to match a wide number of languages. These combinators can be thought of as the looping and branching forms in a traditional language (that is how they are implemented when compiled to bytecode).

  Pattern Signature               What it matches
  ------------------------------- --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  `(choice a b c ...)`            Tries to match a, then b, and so on. Will succeed on the first successful match, and fails if none of the arguments match the text.
  `(+ a b c ...)`                 Alias for `(choice a b c ...)`
  `(sequence a b c)`              Tries to match a, b, c and so on in sequence. If any of these arguments fail to match the text, the whole pattern fails.
  `(* a b c ...)`                 Alias for `(sequence a b c ...)`
  `(any x)`                       Matches 0 or more repetitions of x.
  `(some x)`                      Matches 1 or more repetitions of x.
  `(between min max x)`           Matches between min and max (inclusive) repetitions of x.
  `(at-least n x)`                Matches at least n repetitions of x.
  `(at-most n x)`                 Matches at most n repetitions of x.
  `(repeat n x)`                  Matches exactly n repetitions of x.
  `(if cond patt)`                Tries to match patt only if cond matches as well. cond will not produce any captures.
  `(if-not cond patt)`            Tries to match only if cond does not match. cond will not produce any captures.
  `(not patt)`                    Matches only if patt does not match. Will not produce captures or advance any characters.
  `(! patt)`                      Alias for `(not patt)`
  `(look ?offset patt)`           Matches only if patt matches at a fixed offset. offset can be any integer and defaults to 0. The peg will not advance any characters.
  `(> offset ?patt)`              Alias for `(look offset ?patt)`
  `(to patt)`                     Match until patt is found (not including it in the match). If the end of the input is reached without finding patt, the entire pattern does not match.
  `(thru patt)`                   Match until patt is found (including it in the match). If the end of the input is reached without finding patt, the entire pattern does not match.
  `(backmatch ?tag)`              If tag is provided, matches against the tagged capture. If no tag is provided, matches against the last capture, but only if that capture is untagged. The peg advances if there was a match.
  `(opt patt)`                    Alias for `(between 0 1 patt)`
  `(? patt)`                      Alias for `(between 0 1 patt)`
  `(n patt)`                      Alias for `(repeat n patt)`
  `(sub window-patt patt)`        Match `window-patt`, and if it succeeds match `patt` against the characters that `window-patt` matched. `patt` cannot match more than `window-patt`; it will see end-of-input at the end of the substring matched by `window-patt`. If `patt` also succeeds, `sub` will advance to the end of what `window-patt` matched.
  `(split separator-patt patt)`   Split the remaining input by `separator-patt`, and execute `patt` on each substring. `patt` will execute with its input constrained to the next instance of `separator-patt`, as if narrowed by `(sub (to separator-patt) ...)`. `split` will continue to match separators and patterns until it reaches the end of the input; if you don't want to match to the end of the input you should first narrow it with `(sub ... (split ...))`.
  `(til separator-patt patt)`     If `(to separator-patt)` matches, match `patt` against the characters that `(to separator-patt)` matched, and advance as if `(thru separator-patt)` matched. Any captures in `(to separator-patt)` are dropped.

PEGs try to match an input text with a pattern in a greedy manner. This means that if a rule fails to match, that rule will fail and not try again. The only backtracking provided in a PEG is provided by the `(choice x y z ...)` special, which will try rules in order until one succeeds, and the whole pattern succeeds. If no sub-pattern succeeds, then the whole pattern fails. Note that this means that the order of `x y z` in choice **does** matter. If `y` matches everything that `z` matches, `z` will never succeed.

``` janet
(peg/match '(choice "ant" "bee") "bee") # -> @[]
(peg/match '(+ 3 0) "abcd") # -> @[]

(peg/match '(sequence "x" 2 "y") "x!=y") # -> @[]
(peg/match '(* 1 "a" 1 "b" 1) "{a=b}") # -> @[]

(peg/match '(any "j") "") # -> @[]
(peg/match '(any "j") "j") # -> @[]

(peg/match '(some "J") "") # -> nil
(peg/match '(some "J") "JJJ") # -> @[]

(peg/match '(between 1 3 "Z") "ZZZ") # -> @[]
(peg/match '(between 2 3 "Z") "Z") # -> nil

(peg/match '(at-least 2 "A") "AAAAH!") # -> @[]
(peg/match '(at-least 3 "A") "AA") # -> nil

(peg/match '(at-most 2 "A") "AAA") # -> @[]
(peg/match '(* (at-most 2 "A") "B") "AAB") # -> @[]

(peg/match '(repeat 2 "A") "AAAAH!") # -> @[]
(peg/match '(* (repeat 2 "A") "HH!" -1) "AAHH!") # -> @[]

(peg/match '(if (some (set "aeiou")) 3) "aei") # -> @[]
(peg/match '(if (some (set "aeio")) 3) "uuu") # -> nil

(peg/match '(if-not (some (range "09")) 3) "abc") # -> @[]
(peg/match '(if-not (some (range "09")) 3) "012") # -> nil

(peg/match '(not (set "XYZ")) "A") # -> @[]
(peg/match '(* (not (set "XYZ")) 3 -1) "123") # -> @[]

(peg/match '(! "pegasus") "horse") # -> @[]
(peg/match '(* (! "cat") (set "dgo")) "dog") # -> @[]

(peg/match '(look 1 "b") "ab") # -> @[]
(peg/match '(* 1 (look -1 "a")) "ab") # -> @[]

(peg/match '(> "ahead") "ahead") # -> @[]
(peg/match '(* (> 3 "cat") "my") "my cat") # -> @[]

(peg/match '(to "!") "jump!") # -> @[]
(peg/match '(* (to "!") "!") "jump!") # -> @[]

(peg/match '(thru "?") "swim?") # -> @[]
(peg/match '(* (thru "?") "?") "swim?") # -> nil

# see capturing section for `capture`, `'`, and tagging
(peg/match '(* (capture "a") (backmatch)) "aa") # -> @["a"]
(peg/match ~(* '"a" "b" '(backmatch)) "aba") # -> @["a" "a"]
(peg/match ~(* (capture "a" :x) "b" '(backmatch :x)) "aba") # -> @["a" "a"]

(peg/match '(opt "s") "a") # -> @[]
(peg/match '(* "cat" (opt "s")) "cat") # -> @[]
(peg/match '(* "cat" (opt "s")) "cats") # -> @[]

(peg/match '(? ":") "x") # -> @[]
(peg/match '(some (* (set "xyz") (? ","))) "x,y,z") # -> @[]

(peg/match '(5 (range "az")) "qwerty") # -> @[]
(peg/match '(3 (range "09")) "12x") # -> nil

(peg/match '(sub (to ";") (some (range "az"))) "hello;hola") # -> @[]
(peg/match '(* (sub (to ";") (thru -1)) ";bob") "alice;boba") # -> @[]

(peg/match '(split "," (some (range "09"))) "1,4,9,16,25") # -> @[]
(peg/match '(split (some " ") (any 1)) "a bee  can   do") # -> @[]

(peg/match '(til ";" (some (range "ac"))) "abc_;xyz") # -> @[]
(peg/match '(* (til ";" (some (set "ehy"))) 2 -1) "hey_;hi") # -> @[]
```

## Captures

So far we have only been concerned with "does this text match this language?". This is useful, but it is often more useful to extract data from text if it does match a PEG. The `peg` module uses the concept of a capture stack to extract data from text. As the PEG is trying to match a piece of text, some forms may push Janet values onto the capture stack as a side effect. If the text matches the main PEG language, `(peg/match)` will return the final capture stack as an array.

Capture specials will only push captures to the capture stack if their child pattern matches the text. Most captures specials will match the same text as their first argument pattern. In addition, most specials that produce captures can take an optional argument `tag` that applies a keyword tag to the capture. These tagged captures can then be recaptured via the `(backref tag)` special in subsequent matches. Tagged captures, when combined with the `(cmt)` special, provide a powerful form of look-behind that can make many grammars simpler.

  Pattern Signature             What it matches
  ----------------------------- --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  `(capture patt ?tag)`         Captures all of the text in patt if patt matches. If patt contains any captures, then those captures will be pushed on to the capture stack before the total text.
  `(<- patt ?tag)`              Alias for `(capture patt ?tag)`
  `(quote patt ?tag)`           Another alias for `(capture patt ?tag)`. This allows code like `'patt` to capture a pattern.
  `(group patt ?tag) `          Captures an array of all of the captures in patt.
  `(replace patt subst ?tag)`   Replaces the captures produced by patt by applying subst to them. If subst is a table or struct, will push `(get subst last-capture)` to the capture stack after removing the old captures. If subst is a function, will call subst with the captures of patt as arguments and push the result to the capture stack. Otherwise, will push subst literally to the capture stack.
  `(/ patt subst ?tag)`         Alias for `(replace patt subst ?tag)`
  `(constant k ?tag)`           Captures a constant value and advances no characters.
  `(argument n ?tag)`           Captures the nth extra argument to the match function and does not advance.
  `(position ?tag)`             Captures the current index into the text and advances no input.
  `($ ?tag)`                    Alias for `(position ?tag)`.
  `(column ?tag)`               Captures the column number of the current position in the matched text.
  `(line ?tag)`                 Captures the line number of the current position in the matched text.
  `(accumulate patt ?tag)`      Capture a string that is the concatenation of all captures in patt. This will try to be efficient and not create intermediate strings if possible.
  `(% patt ?tag)`               Alias for `(accumulate patt ?tag)`
  `(cmt patt fun ?tag)`         Invokes `fun` with all of the captures of `patt` as arguments (if `patt` matches). If the result is truthy, then captures the result. The whole expression fails if `fun` returns false or nil.
  `(cms patt fun ?tag)`         Invokes `fun` with all of the captures of `patt` as arguments (if `patt` matches). If the result is a tuple or array, each element of the indexed type is captured separately (i.e. the indexed type is spliced). If the result is any other truthy non-indexed type, the result is captured as is (i.e. as with `cmt`). The whole expression fails if `fun` returns false or nil.
  `(backref tag ?tag)`          Duplicates the last capture with the tag `tag`. If no such capture exists then the match fails.
  `(-> tag ?tag)`               Alias for `(backref tag)`.
  `(unref patt ?tag)`           Lets a user "scope" tagged captures. After the rule has matched, all captures with the given tag can no longer be referred to by their tag. However, such captures from outside rule are kept as is. If no tag is given, all tagged captures from rule are unreferenced. Note that this doesn't drop the captures, merely removes their association with the tag. This means subsequent calls to backref and backmatch will no longer "see" these tagged captures.
  `(error ?patt)`               Throws a Janet error. If optional argument `patt` is provided and it matches successfully, the error thrown will be the last capture of `patt`, or a generic error if `patt` produces no captures. If no argument is provided, a generic error is thrown. If `patt` does not match, no error will be thrown.
  `(drop patt)`                 Ignores (drops) all captures from patt.
  `(only-tags patt)`            Ignores all captures from `patt`, while making tagged captures within `patt` available for future back-referencing.
  `(nth index patt ?tag)`       Capture one of the captures in `patt` at `index`. If no such capture exists, then the match fails.
  `(uint num-bytes ?tag)`       Capture a little endian, unsigned, two's complement integer from `num-bytes`. Works for 1 to 8 byte integers.
  `(uint-be num-bytes ?tag)`    Capture a big endian, unsigned, two's complement integer from `num-bytes`. Works for 1 to 8 byte integers.
  `(int num-bytes ?tag)`        Capture a little endian, signed, two's complement integer from `num-bytes`. Works for 1 to 8 byte integers.
  `(int-be num-bytes ?tag)`     Capture a big endian, signed, two's complement integer from `num-bytes`. Works for 1 to 8 byte integers.
  `(lenprefix n patt)`          Matches n repetitions of a pattern, where n is supplied from other parsed input and is not a constant.
  `(number patt ?base ?tag)`    Capture a number parsed from the matched pattern. This uses the same parser as Janet itself, so it supports all numeric notation allowed in Janet files. To tag the capture without forcing a particular base, use `(number patt nil :tag)`.

``` janet
(peg/match '(capture "x") "xy") # -> @["x"]
(peg/match '(<- "x") "xy") # -> @["x"]
(peg/match ''"x" "xy") # -> @["x"]
(peg/match ~'"x" "xy") # -> @["x"]
(peg/match '(* 1 (capture "b")) "ab") # -> @["b"]

(peg/match '(* (capture "a" :x) 1 (backref :x)) "a;b") # -> @["a" "a"]
(peg/match '(* (<- "a" :y) (-> :y)) "a;b") # -> @["a" "a"]

(peg/match '(group (* '1 '1 '1)) "abc") # -> @[@["a" "b" "c"]]

(peg/match '(replace (capture 1) {"x" :ant "y" :bee}) "x") # -> @[:ant]
(peg/match ~(replace (* '1 '1) ,(fn [x y] [y x])) "01") # -> @[["1" "0"]]
(peg/match ~(/ '(to "=") @{"a" "apricot"}) "a=3") # -> @["apricot"]
(peg/match ~(/ (* '(to ",") 1 '(to -1)) ,|{$0 $1}) "x,y") # -> @[{"x" "y"}]

(peg/match ~(constant :smile) "whatever") # -> @[:smile]

(peg/match ~(argument 1) "ursula" 0 :franklin :leguin) # -> @[:leguin]

(peg/match ~(position) "run") # -> @[0]
(peg/match ~(* (to -1) (position)) "slam dunk") # -> @[9]
(peg/match ~(some (* ($) (to ",") 1)) "i,j,k,l,") # -> @[0 2 4 6]

(peg/match ~(column) "0123") # -> @[1]
(peg/match ~(* 2 (column)) "0123") # -> @[3]

(peg/match ~(line) "0123") # -> @[1]
(peg/match ~(* 2 (line)) "0\n1") # -> @[2]

(peg/match ~(accumulate (* '1 1 '1 1 '1)) "c,a,t") # -> @["cat"]
(peg/match ~(% (some (* 1 '(to ";") ";"))) "fee;fie;foe;") # -> @["eeieoe"]

(peg/match ~(cmt '(to -1) ,keyword) "greetings") # -> @[:greetings]
(peg/match ~(cmt (* '1 '1) ,|[$0 $1]) "xy") # -> @[["x" "y"]]
(peg/match ~(cmt (* '1 "=" '1) ,table) "x=1") # -> @[@{"x" "1"}]

(peg/match ~(cms '(to -1) ,keyword) "greetings") # -> @[:greetings]
(peg/match ~(cms (* '1 '1) ,|[$0 $1]) "xy") # -> @["x" "y"]

(peg/match ~(* (<- 1 :x) (<- 1 :x) (-> :x)) "xy") # -> @["x" "y" "y"]
(peg/match ~(* (<- 1 :x) (unref (<- 1 :x) :x) (-> :x)) "xy") # -> @["x" "y" "x"]
(peg/match ~(* (<- 1 :x) (unref (<- 1 :x)) (-> :x)) "xy") # -> @["x" "y" "x"]

(last (protect (peg/match ~(error (* 1 '1 '1)) "abc"))) # -> "c"
(last (protect (peg/match ~(error 1) "a"))) # -> "match error at line 1, column 1"
(last (protect (peg/match ~(error) ""))) # -> "match error at line 1, column 1"
(peg/match ~(error -1) "nah") # -> nil

(peg/match ~(drop (capture 1)) "x") # -> @[]

(peg/match ~(* (only-tags (* (<- 1 :x) 1)) (backref :x)) "xy") # -> @["x"]

(peg/match ~(nth 2 (* '1 '1 '1)) "abc") # -> @["c"]

(peg/match ~(uint 1) "a") # -> @[97]
(peg/match ~(uint 2) "\xFF\x7F") # -> @[32767]

(peg/match ~(uint-be 1) "a") # -> @[97]
(peg/match ~(uint-be 2) "\xFF\x7F") # -> @[65407]
(peg/match ~(uint-be 2) "\x7F\xFF") # -> @[32767]

(peg/match ~(int 1) "\x80") # -> @[-128]
(peg/match ~(int 2) "\xFF\x7F") # -> @[32767]

(peg/match ~(int-be 1) "\x80") # -> @[-128]
(peg/match ~(int-be 2) "\xFF\x7F") # -> @[-129]
(peg/match ~(int-be 2) "\x7F\xFF") # -> @[32767]

(peg/match '(number (range "09")) "8") # -> @[8]
(peg/match '(number (some (range "07")) 8) "10") # -> @[8]
(peg/match '(number (some (range "09" "AF")) 16) "FF") # -> @[255]

# length obtained from top of capture stack placed there via `number`
(peg/match ~(lenprefix (number (range "09")) '1) "2xy") # -> @["x" "y"]
```

## Grammars and recursion

The feature that makes PEGs so much more powerful than pattern matching solutions like (vanilla) regex is mutual recursion. To do recursion in a PEG, you can wrap multiple patterns in a grammar, which is a Janet struct or table. The patterns must be named by keywords, which can then be used in all sub-patterns in the grammar.

Each grammar, defined by a struct or table, must also have a main rule, called `:main`, that is the pattern that the entire grammar is defined by.

An example grammar that uses mutual recursion:

``` janet
(def my-grammar
 '{:a (* "a" :b "a")
   :b (* "b" (+ :a 0) "b")
   :main (* "(" :b ")")})

(peg/match my-grammar "(bb)") # -> @[]
(peg/match my-grammar "(babbab)") # -> @[]
(peg/match my-grammar "(baab)") # -> nil
(peg/match my-grammar "(babaabab)") # -> nil
```

Keep in mind that recursion is implemented with a stack, meaning that very recursive grammars can overflow the stack. The compiler is able to turn some recursion into iteration via tail-call optimization, but some patterns may fail on large inputs. It is also possible to construct (very poorly written) patterns that will result in long loops and be very slow in general.

## Built-in patterns

Besides the primitive patterns and pattern combinators given above, the `peg` module also provides a default grammar with a handful of commonly used patterns. All of these shorthands can be defined with the combinators above and primitive patterns, but you may see these aliases in other grammars and they can make grammars simpler and easier to read.

  Name    Expanded                   Description
  ------- -------------------------- -----------------------------------------------------------
  `:d`    `(range "09")`             Matches an ASCII digit.
  `:a`    `(range "az" "AZ")`        Matches an ASCII letter.
  `:w`    `(range "az" "AZ" "09")`   Matches an ASCII digit or letter.
  `:s`    `(set " \t\r\n\0\f\v")`    Matches an ASCII whitespace character.
  `:h`    `(range "09" "af" "AF")`   Matches a hex character.
  `:D`    `(if-not :d 1)`            Matches a character that is not an ASCII digit.
  `:A`    `(if-not :a 1)`            Matches a character that is not an ASCII letter.
  `:W`    `(if-not :w 1)`            Matches a character that is not an ASCII digit or letter.
  `:S`    `(if-not :s 1)`            Matches a character that is not ASCII whitespace.
  `:H`    `(if-not :h 1)`            Matches a character that is not a hex character.
  `:d+`   `(some :d)`                Matches 1 or more ASCII digits.
  `:a+`   `(some :a)`                Matches 1 or more ASCII letters.
  `:w+`   `(some :w)`                Matches 1 or more ASCII digits and letters.
  `:s+`   `(some :s)`                Matches 1 or more ASCII whitespace characters.
  `:h+`   `(some :h)`                Matches 1 or more hex characters.
  `:d*`   `(any :d)`                 Matches 0 or more ASCII digits.
  `:a*`   `(any :a)`                 Matches 0 or more ASCII letters.
  `:w*`   `(any :w)`                 Matches 0 or more ASCII digits and letters.
  `:s*`   `(any :s)`                 Matches 0 or more ASCII whitespace characters.
  `:h*`   `(any :h)`                 Matches 0 or more hex characters.

All of these aliases are defined in `default-peg-grammar`, which is a table that maps from the alias name to the expanded form. You can even add your own aliases here which are then available for all PEGs in the program. Modifiying this table will not affect already compiled PEGs.

## String searching and other idioms

Although all pattern matching is done in anchored mode, operations like global substitution and searching can be implemented with the PEG module. A simple Janet function that produces PEGs that search for strings shows how captures and looping specials can be composed, and how quasiquoting can be used to embed values in patterns.

``` janet
(defn finder
 "Creates a peg that finds all locations of str in the text."
 [str]
 (peg/compile ~(any (+ (* ($) ,str) 1))))

(def where-are-the-dogs? (finder "dog"))

(peg/match where-are-the-dogs? "dog dog cat dog") # -> @[0 4 12]

# Our finder function also works on any pattern, not just strings.

(def find-cats (finder '(* "c" (some "a") "t")))

(peg/match find-cats "cat ct caat caaaaat cat") # -> @[0 7 12 20]
```

We can also wrap a PEG to turn it into a global substitution grammar with the accumulate special `(%)`.

``` janet
(defn replacer
 "Creates a peg that replaces instances of patt with subst."
 [patt subst]
 (peg/compile ~(% (any (+ (/ (<- ,patt) ,subst) (<- 1))))))
```

# Prototypes

To support basic generic programming, Janet tables support a prototype table. A prototype table contains default values for a table that are looked up if certain keys are not found in the original table. This allows many similar tables to share contents without duplicating memory.

``` janet
# simple object oriented behavior
(def proto1
  @{:type :custom1
    :behave (fn [self x] (print "behaving " x))})
(def proto2
  @{:type :custom2
    :behave (fn [self x] (print "behaving 2 " x))})

(def thing1 (table/setproto @{} proto1))
(def thing2 (table/setproto @{} proto2))

(thing1 :type) # -> :custom1
(thing2 :type) # -> :custom2

# prints "behaving :a"
(:behave thing1 :a)
# prints "behaving 2 :b"
(:behave thing2 :b)
```

Looking up a value in a table with a prototype can be summed up with the following algorithm.

1.  `(get my-table my-key)` is called.
2.  `my-table` is checked for the key `my-key`. If there is a value for the key, it is returned.
3.  Otherwise, if there is a prototype table for `my-table`, set `my-table` = `my-table's prototype` and go to 2. Otherwise go to 4.
4.  Return `nil` (the key was not found).

Janet will check up to about a 1000 prototypes recursively by default before giving up and returning `nil`. This is to prevent an infinite loop. This limit can be changed by adjusting the `JANET_RECURSION_GUARD` value in `janet.h`.

If `table/clone` is used on a table, the resulting table will share the original's prototype.

``` janet
(def proto1 @{:type :custom1})

(def tab1 @{})
(get tab1 :type) # -> nil
(table/setproto tab1 proto1)
(get tab1 :type) # -> :custom1

(def tab2 (table/clone tab1))
(get tab2 :type) # -> :custom1

(put proto1 :box :treasure)

(get tab1 :box) # -> :treasure
(get tab2 :box) # -> :treasure

# tab1 and tab2 have the same prototype
(= (table/getproto tab1) (table/getproto tab2)) # -> true
```

If using prototypes within nested data structures, see the Copying section of the Data Structures chapter.

Note that structs also support prototype structs in a manner similar to that for tables.

Janet prototypes are not as expressive as metatables in Lua and many other languages. This is by design, as adding Lua- or Python-like capabilities would not be technically difficult. Users should prefer plain data and functions that operate on them rather than mutable objects with methods. However, some object-oriented capabilities are useful in Janet for systems that require extra flexibility.

# The Janet Abstract Machine

The Janet language is implemented on top of an abstract machine (AM). The compiler converts Janet data structures to this bytecode, which can then be efficiently executed from inside a C program. To understand Janet bytecode, it is useful to understand the abstractions used inside the Janet AM, as well as the C types used to implement these features.

## The stack = the fiber

A Janet fiber is the type used to represent multiple concurrent processes in Janet. It is basically a wrapper around the idea of a stack. The stack is divided into a number of stack frames (`JanetStackFrame *` in C), each of which contains information such as the function that created the stack frame, the program counter for the stack frame, a pointer to the previous frame, and the size of the frame. Each stack frame also is paired with a number of registers.

    X: Slot

    X
    X - Stack Top, for next function call.
    -----
    Frame next
    -----
    X
    X
    X
    X
    X
    X
    X - Stack 0
    -----
    Frame 0
    -----
    X
    X
    X - Stack -1
    -----
    Frame -1
    -----
    X
    X
    X
    X
    X - Stack -2
    -----
    Frame -2
    -----
    ...
    ...
    ...
    -----
    Bottom of stack

Fibers also have an incomplete stack frame for the next function call on top of their stacks. Making a function call involves pushing arguments to this temporary stack frame, and then invoking either the `CALL` or `TCALL` instructions. Arguments for the next function call are pushed via the `PUSH`, `PUSH2`, `PUSH3`, and `PUSHA` instructions. The stack of a fiber will grow as large as needed, although by default Janet will limit the maximum size of a fiber's stack. The maximum stack size can be modified on a per-fiber basis.

The slots in the stack are exposed as virtual registers to instructions. They can hold any Janet value.

## Closures

All functions in Janet are closures; they combine some bytecode instructions with 0 or more environments. In the C source, a closure (hereby the same as a function) is represented by the type `JanetFunction *`. The bytecode instruction part of the function is represented by `JanetFuncDef *`, and a function environment is represented with `JanetFuncEnv *`.

The function definition part of a function (the 'bytecode' part, `JanetFuncDef *`), also stores various metadata about the function which is useful for debugging, as well as constants referenced by the function.

## C functions

Janet uses C functions to bridge to native code. A C function (`JanetCFunction *` in C) is a C function pointer that can be called like a normal Janet closure. From the perspective of the bytecode instruction set, there is no difference in invoking a C function and invoking a normal Janet function.

## Bytecode format

Janet bytecode operates on an array of identical registers that can hold any Janet value (`Janet *` in C). Most instructions have a destination register, and 1 or 2 source registers. Registers are simply indices into the stack frame, which can be thought of as a constant-sized array.

Each instruction is a 32-bit integer, meaning that the instruction set is a constant-width RISC instruction set like MIPS. The opcode of each instruction is the least significant byte of the instruction. The highest bit of this leading byte is reserved for debugging purpose, so there are 128 possible opcodes encodable with this scheme. Not all of these possible opcodes are defined, and undefined opcodes will trap the interpreter and emit a debug signal. Note that this means an unknown opcode is still valid bytecode, it will just put the interpreter into a debug state when executed.

    X - Payload bits
    O - Opcode bits

       4    3    2    1
    +----+----+----+----+
    | XX | XX | XX | OO |
    +----+----+----+----+

Using 8 bits for the opcode leaves 24 bits for the payload, which may or may not be utilized. There are a few instruction variants that divide these payload bits.

-   0 arg - Used for noops, returning `nil`, or other instructions that take no arguments. The payload is essentially ignored.
-   1 arg - All payload bits correspond to a single value, usually a signed or unsigned integer. Used for instructions of 1 argument, like returning a value, yielding a value to the parent fiber, or doing a (relative) jump.
-   2 arg - Payload is split into byte 2 and bytes 3 and 4. The first argument is the 8-bit value from byte 2, and the second argument is the 16-bit value from bytes 3 and 4 (`instruction >> 16`). Used for instructions of two arguments, like move, normal function calls, conditionals, etc.
-   3 arg - Bytes 2, 3, and 4 each correspond to an 8-bit argument. Used for arithmetic operations, emitting a signal, etc.

These instruction variants can be further refined based on the semantics of the arguments. Some instructions may treat an argument as a slot index, while other instructions will treat the argument as a signed integer literal, an index for a constant, an index for an environment, or an unsigned integer. Keeping the bytecode fairly uniform makes verification, compilation, and debugging simpler.

## Instruction reference

A listing of all opcode values can be found in `janet.h`. The Janet assembly short names can be found in `src/core/asm.c`. In this document, we will refer to the instructions by their short names as presented to the assembler rather than their numerical values.

Each instruction is also listed with a signature, which are the arguments the instruction expects. There are a handful of instruction signatures, which combine the arity and type of the instruction. The assembler does not do any type-checking per closure, but does prevent jumping to invalid instructions and failure to return or error.

### Notation

-   The '\$' prefix indicates that an instruction parameter is acting as a virtual register (slot). If a parameter does not have the '\$' suffix in the description, it is acting as some kind of literal (usually an unsigned integer for indexes, and a signed integer for literal integers).
-   Some operators in the description have the suffix 'i' or 'r'. These indicate that these operators correspond to integers or real numbers only, respectively. All bit-wise operators and bit shifts only work with integers.
-   The `>>>` indicates unsigned right shift, as in Java. Because all integers in Janet are signed, we differentiate the two kinds of right bit shift.
-   The 'im' suffix in the instruction name is short for "immediate".

### Reference table

  Instruction   Signature                    Description
  ------------- ---------------------------- -----------------------------------------------------
  `add`         `(add dest lhs rhs)`         \$dest = \$lhs + \$rhs
  `addim`       `(addim dest lhs im)`        \$dest = \$lhs + im
  `band`        `(band dest lhs rhs)`        \$dest = \$lhs & \$rhs
  `bnot`        `(bnot dest operand)`        \$dest = \~\$operand
  `bor`         `(bor dest lhs rhs)`         \$dest = \$lhs \| \$rhs
  `bxor`        `(bxor dest lhs rhs)`        \$dest = \$lhs \^ \$rhs
  `call`        `(call dest callee)`         \$dest = call(\$callee, args)
  `clo`         `(clo dest index)`           \$dest = closure(defs\[\$index\])
  `cmp`         `(cmp dest lhs rhs)`         \$dest = janet_compare(\$lhs, \$rhs)
  `cncl`        `(cncl dest fiber err)`      Resume fiber, but raise error immediately
  `div`         `(div dest lhs rhs)`         \$dest = \$lhs / \$rhs
  `divf`        `(divf dest lhs rhs)`        \$dest = floor(\$lhs / \$rhs)
  `divim`       `(divim dest lhs im)`        \$dest = \$lhs / im
  `eq`          `(eq dest lhs rhs)`          \$dest = \$lhs == \$rhs
  `eqim`        `(eqim dest lhs im)`         \$dest = \$lhs == im
  `err`         `(err message)`              Throw error \$message.
  `get`         `(get dest ds key)`          \$dest = \$ds\[\$key\]
  `geti`        `(geti dest ds index)`       \$dest = \$ds\[index\]
  `gt`          `(gt dest lhs rhs)`          \$dest = \$lhs \> \$rhs
  `gte`         `(gte dest lhs rhs)`         \$dest = \$lhs \>= \$rhs
  `gtim`        `(gtim dest lhs im)`         \$dest = \$lhs \> im
  `in`          `(in dest ds key)`           \$dest = \$ds\[\$key\] using \`in\`
  `jmp`         `(jmp offset)`               pc += offset
  `jmpif`       `(jmpif cond offset)`        if \$cond pc += offset else pc++
  `jmpni`       `(jmpni cond offset)`        if \$cond == nil pc += offset else pc++
  `jmpnn`       `(jmpnn cond offset)`        if \$cond != nil pc += offset else pc++
  `jmpno`       `(jmpno cond offset)`        if \$cond pc++ else pc += offset
  `ldc`         `(ldc dest index)`           \$dest = constants\[index\]
  `ldf`         `(ldf dest)`                 \$dest = false
  `ldi`         `(ldi dest integer)`         \$dest = integer
  `ldn`         `(ldn dest)`                 \$dest = nil
  `lds`         `(lds dest)`                 \$dest = current closure (self)
  `ldt`         `(ldt dest)`                 \$dest = true
  `ldu`         `(ldu dest env index)`       \$dest = envs\[env\]\[index\]
  `len`         `(len dest ds)`              \$dest = length(ds)
  `lt`          `(lt dest lhs rhs)`          \$dest = \$lhs \< \$rhs
  `lte`         `(lte dest lhs rhs)`         \$dest = \$lhs \<= \$rhs
  `ltim`        `(ltim dest lhs im)`         \$dest = \$lhs \< im
  `mkarr`       `(mkarr dest)`               \$dest = call(array, args)
  `mkbtp`       `(mkbtp dest)`               \$dest = call(tuple/brackets, args)
  `mkbuf`       `(mkbuf dest)`               \$dest = call(buffer, args)
  `mkstr`       `(mkstr dest)`               \$dest = call(string, args)
  `mkstu`       `(mkstu dest)`               \$dest = call(struct, args)
  `mktab`       `(mktab dest)`               \$dest = call(table, args)
  `mktup`       `(mktup dest)`               \$dest = call(tuple, args)
  `mod`         `(mod dest lhs rhs)`         \$dest = \$lhs mod \$rhs
  `movf`        `(movf src dest)`            \$dest = \$src
  `movn`        `(movn dest src)`            \$dest = \$src
  `mul`         `(mul dest lhs rhs)`         \$dest = \$lhs \* \$rhs
  `mulim`       `(mulim dest lhs im)`        \$dest = \$lhs \* im
  `neq`         `(neq dest lhs rhs)`         \$dest = \$lhs != \$rhs
  `neqim`       `(neqim dest lhs im)`        \$dest = \$lhs != \$im
  `next`        `(next dest ds key)`         \$dest = next(\$ds, \$key)
  `noop`        `(noop)`                     Does nothing.
  `prop`        `(prop dest val fiber)`      Propagate (Re-raise) a signal that has been caught.
  `push`        `(push val)`                 Push \$val on args
  `push2`       `(push2 val1 val2)`          Push \$val1, \$val2 on args
  `push3`       `(push3 val1 val2 val3)`     Push \$val1, \$val2, \$val3, on args
  `pusha`       `(pusha array)`              Push values in \$array on args
  `put`         `(put ds key val)`           \$ds\[\$key\] = \$val
  `puti`        `(puti ds val index)`        \$ds\[index\] = \$val
  `rem`         `(rem dest lhs rhs)`         \$dest = \$lhs % \$rhs
  `res`         `(res dest fiber val)`       \$dest = resume \$fiber with \$val
  `ret`         `(ret val)`                  Return \$val
  `retn`        `(retn)`                     Return nil
  `setu`        `(setu val env index)`       envs\[env\]\[index\] = \$val
  `sig`         `(sig dest value sigtype)`   \$dest = emit \$value as sigtype
  `sl`          `(sl dest lhs rhs)`          \$dest = \$lhs \<\< \$rhs
  `slim`        `(slim dest lhs shamt)`      \$dest = \$lhs \<\< shamt
  `sr`          `(sr dest lhs rhs)`          \$dest = \$lhs \>\> \$rhs
  `srim`        `(srim dest lhs shamt)`      \$dest = \$lhs \>\> shamt
  `sru`         `(sru dest lhs rhs)`         \$dest = \$lhs \>\>\> \$rhs
  `sruim`       `(sruim dest lhs shamt)`     \$dest = \$lhs \>\>\> shamt
  `sub`         `(sub dest lhs rhs)`         \$dest = \$lhs - \$rhs
  `subim`       `(subim dest lhs im)`        \$dest = \$lhs - im
  `tcall`       `(tcall callee)`             Return call(\$callee, args)
  `tchck`       `(tchck slot types)`         Assert \$slot matches types

# The Event Loop

Janet comes with a powerful concurrency model out of the box - the event loop. The event loop provides concurrency within a single thread by allowing cooperating fibers to yield instead of blocking forward progress. This is a form of cooperative multi-threading that can be useful in many applications, like situations where there are many concurrent, IO-bound tasks. This means tasks that spend most of their execution time waiting for network or disk, rather than using CPU time.

Most event loop functionality in Janet is exposed through the `ev/` module, but many other functions outside this module will interact with the event loop.

## An Overview of the Event Loop

Janet is by no means the first language to provide an event loop, and most languages or tools that provide them work in the same general way.

All programs in Janet are wrapped in an implicit loop that will run until all tasks are complete. The following is pseudo-code describing how the event loop works - the event loop code is all actually implemented directly in the runtime for efficiency.

``` janet
# Functions that yield to the event loop will put (fiber/root) here.
(def pending-tasks @[])

# Pseudo-code of the event loop scheduler
(while (not (empty? pending-tasks))
  (def [root-fiber data] (wait-for-next-event))
  (resume root-fiber data))
```

Each `root-fiber`, or task, is a fiber that will be automatically resumed when an event (or sequence of events) that it is waiting for occurs. Generally, one should not manually resume tasks - the event loop will call `resume` when the completion event occurs.

To be precise, a task is just any fiber that was scheduled to run by the event loop. Therefore, all tasks are fibers, but not all fibers are tasks. You can get the currently executing task in Janet with `(fiber/root)`.

## Blocking the Event Loop

When using the event loop, it is important to be aware that CPU bound loops will block all other tasks on the event loop. For example, an infinite while loop that does not yield to the event loop will bring the entire thread to a halt! This is generally considered to be one of the biggest drawbacks to cooperative multi-threading, so be cautious and do not mix in blocking functions into a program that uses the event loop. Many functions in Janet's core library will not block when the event loop is enabled, but a few will. All functions in the `file/` module will block, so be careful when using these with networked files. These functions may be changed or deprecated in the future. Other blocking functions include `os/sleep` and `getline`.

NOTE: This means that getting input from the repl will block the event loop! Be careful of this when trying to use `ev/` functions from the built in repl. Instead, you can use a stream-based repl such as `spork/netrepl` which will interact well with the event loop.

## Creating Tasks

A default Janet program has a single task that will run until complete. To create new tasks, Janet provides two built-in functions - `ev/go` and `ev/call`. `ev/call` is implemented in terms of `ev/go`, and other macros and functions are wrappers around these two functions.

``` janet
(defn worker
  "Does some work."
  [name n]
  (for i 0 n
    (print name " working " i "...")
    (ev/sleep 0.5))
  (print name " is done!"))

# Start bob working in a new task with ev/call
(ev/call worker "bob" 10)

(ev/sleep 0.25)

# Start sally working in a new task with ev/go
(ev/go (fiber/new |(worker "sally" 20)))

(ev/sleep 11)
(print "Everyone should be done by now!")
```

This example will start two worker tasks that will run concurrently with each other. The `ev/call` function takes a function as well as its arguments and calls that function inside a new task. `ev/call` returns the newly created task fiber immediately.

The more general way to start new tasks is `ev/go`, which takes as an argument a fiber to be resumed by the event loop scheduler. `ev/go` allows the programmer to customize fiber flags as well as specify a supervisor channel for the newly created task.

Lastly, there is the `ev/spawn` macro for concisely running a series of forms in a new task.

### Task Communication

To communicate between tasks, the `ev/` module offers two abstractions: streams and channels. Both abstraction works as FIFO (First In, First Out) data structures, but operate on different kinds of data. Channels allow the programmer to communicate by sending any Janet value as messages, and only work inside a thread - they do not allow communication between threads, processes, or over the network. Streams are wrappers around file descriptors and operate on streams of bytes. Streams can communicate across threads, processes, and across the network.

With these constraints, channels are preferred for things like internal queues and between-task communication, where streams are useful for most everything else.

## Channels

Channels are based around a queue abstraction, where producer tasks will add items to the channel with `ev/give`, and consumer tasks will remove items from the channel with `ev/take`. If there are no items in the channel when `ev/take` is called, the consumer will suspend until a producer gives an item to the channel. Similarly, if a task gives to a full channel, it will suspend until a consumer takes an item from the queue, freeing up space for the producer to give an item to the channel.

Internally, channels are infinitely expanding queues, so one might think that they never need to be "full", but allowing channels to fill up and suspend writers allows for back pressure. Back pressure means that a task can indicate to other tasks that it is "backed up", and that they should stop sending it "work".

``` janet
# Create a new channel with a limit of 10 items.
(def channel (ev/chan 10))

# Write to the channel forever
(ev/spawn
  (forever
    (ev/give channel (math/random))))

(defn consumer
  "Take from the channel forever."
  [name delay]
  (forever
    (def item (ev/take channel))
    (print name " got item " item)
    (ev/sleep delay)))

(ev/call consumer "bob" 1)
(ev/call consumer "sally" 0.63)

# Call (ev/sleep 1) to see some results
```

## Streams

Streams let Janet do IO without blocking. They provide a very similar interface to files, with a few extra caveats and capabilities. There are several ways to acquire streams, such as using the `net/` module, `os/open`, and `os/pipe`.

To read from a stream, use `ev/read` or `ev/chunk`. These can also be accessed with `:read` and `:chunk` methods on streams.

To write to a stream, use the function `ev/write`. This can be referenced as the `:write` method on streams as well.

For some examples on how to use streams, see documentation on networking in Janet.

## Cancellation

Sometimes, IO operations can take too long or even hang indefinitely. Janet offers `ev/cancel` to interrupt and cancel an ongoing IO operation. This will cause the canceled task to be resumed but immediately error. From the point of view of the canceled task, it will look as though the last function that yielded to the event loop raised an error.

Macros like `try` and `protect` will continue to work just as if the cancellation error was any other error.

``` janet
(def f
  (ev/spawn
    (print "starting long io...")
    (ev/sleep 10000)
    (print "finished long io!")))

# wait 2 seconds before canceling the long IO.
(ev/sleep 2)
(ev/cancel f "canceled")
```

## Supervisor Channels

An interesting problem with supporting multiple tasks is error handling - if a task raises an error (or any other uncaught signal), who should handle it? The programmer often wants to know when a task fails (or finishes), and then continue with some other code. Alternatively, it might be desirable to try again a number of times before really giving up.

Janet has the concept of supervisor channels to support this. When a new task is scheduled with `ev/go`, one can optionally specify a channel to set as the new tasks supervisor. When the task yields to the event loop, or raises any kind of fiber signal, a message is automatically written to the supervisor channel. Another task can then continuously listen on that channel to monitor other tasks, handling errors or restarting them. This is a powerful pattern that can be used to build robust applications that gracefully handle failure.

``` janet
(def channel (ev/chan))

(var counter 0)

(defn worker
  "A worker that is unreliable and sometimes fails."
  []
  (repeat 50
    (print "working...")
    (ev/sleep 0.1)
    (when (> 0.05 (math/random))
      (print "worker errored out!")
      (error "unexpected error"))
    (++ counter))
  (print "worker finished normally!"))

(defn start-worker
  "Start a worker with the given channel as its supervisor"
  []
  (print "starting new worker...")
  (ev/go (fiber/new worker :tp) nil channel))

# make sure there are always two workers until counter gets to 100
(start-worker)
(forever
  (start-worker)
  (def [status fiber] (ev/take channel))
  (print "worker " fiber " completed with status :" status)
  (if (>= counter 100) (break)))
```

The fiber mask argument (`:tp` above) determines what signals are automatically written to the supervisor channel. By default, the fiber will only write to the supervisor channel when it completes successfully, with the message `[:ok fiber]`. The most useful setting here is `:t`, which causes the fiber to write an event to the supervisor channel when it terminates. These events will be tuples of 2 arguments, `(signal fiber)`.

A task can also write custom messages to its supervisor with `ev/give-supervisor`.

## Standard streams

`stdin`

, `stdout`, and `stderr` in janet core API are files. File operations block the event loop. Functions in spork/stream module create standard streams that don't block the event loop, but they don't work on microsoft windows.

# Multithreading

Multithreading is the process of running a program on multiple threads at the same time, usually to improve throughput. Threads allow your program to take full advantage of the multiple processors on modern CPUs letting you do work in the background without stopping the main program flow, or breaking up an expensive operation to run on multiple processors.

Janet's `ev/` module supports spawning native operating system threads in a way that is compatible with other `ev/` functions and will not block the event loop.

For the most part, Janet values are not shared between threads. Each thread has its own Janet heap, which means threads behave more like processes that communicate by message passing. However, this does not prevent native code from sharing memory across these threads. Without native extensions, however, the only way for two Janet threads to communicate directly is through message passing with threaded channels.

By default, a Janet program will not exit until all threads have terminated.

## Creating threads

The most primitive way to create a thread is `(ev/thread fiber &opt value flags supervisor)`. This will start and wait for a message containing a function that it will run as the main body.

``` janet
(defn worker
  []
  (print "New thread started!"))

# Create a new thread and wait for it to complete.
(ev/thread (fiber/new worker :t))
```

By itself, the above code isn't very useful because the main fiber will suspend until the new thread is complete. But it is quite useful to have threads suspend execution of the calling fiber by default - we can then easily have a thread wrapped with a fiber to be handled like other asynchronous tasks in the `ev/` module. To run the thread in the background, you can either use the `:n` flag, or wrap the call to `ev/thread` in its own fiber.

``` janet
(ev/thread (fiber/new worker :t) nil :n)

(ev/spawn
  (ev/thread (fiber/new worker :t)))
```

To make this process easier, Janet comes with a few built-in macros, `ev/spawn-thread` to run a block of code in a new thread, return immediately, and `ev/do-thread` to run a block of code but wait for it to return.

``` janet
(ev/spawn-thread
  (print "New thread started!"))

(ev/do-thread
  (print "New thread started!"))
```

## Sending and receiving messages

Threads in Janet do not share a memory heap and must communicate via threaded channels. Threaded channels behave much like normal channels in the `ev/` module, with the only difference being that they can send values between threads by copying messages. Threaded channels are used for both communication and coordination between threads.

Threaded channels can be created with `ev/thread-chan`.

``` janet
# Create a threaded channel with space for 10 values
(def thread-channel (ev/thread-chan 10))

(ev/spawn-thread
 (repeat 10
  (def item (ev/take thread-channel))
  (print "got " item)))

(repeat 10
 (os/sleep 0.2)
 (ev/give thread-channel :item))
```

## Thread Supervisors

Threaded channels can also be used as supervisors for spawned threads. A supervisor is a channel that receives messages whenever an event, like an error, occurs in the supervised thread. Another fiber or thread can then read from this supervisor channel and handle the errors, usually by either logging the event, retrying the operation, or canceling other operations.

Thread supervisors need to be specified when creating the thread.

``` janet
(def supervisor (ev/thread-chan 10))

(defn worker
 []
 (repeat 10
  (if (< 0.9 (math/random))
   (error "oops!")))
 (print "done!"))

# Start a worker thread that will signal events on the supervisor channel
(ev/thread worker nil :n supervisor)

# Get one event from the supervisor channel (on the initial thread here)
# It will either be (:error "oops!" nil) or (:ok nil nil).
(def event (ev/take supervisor))
(pp event)
```

Events from thread supervisors are much like events from normal fiber supervisors, but the first argument is not an entire copy of the fiber or thread, it is the event name. In the above example, depending on whether or not the "oops!" error was triggered, `event` will be either `(:error "oops!" nil)` or `(:ok nil nil)`. `:error` and `:ok` correspond to `(fiber/status f)`, while `"oops!"` and `nil` to `(fiber/last-value)` of the main fiber of the child thread. The third element of the tuple is the associated task id, if the fiber has an associated environment, or `nil` otherwise.

# Networking

The internet is a huge part of our daily lives in the 21st century, and the situation is no different for programmers. Janet has basic support for connecting to the internet out of the box with the `net/` module.

The `net/` module provides a socket-based networking interface that is portable, simple, and general. The net module provides both client and server abstractions for TCP sockets (streams), UDP (datagrams), IPv4, IPv6, DNS, and unix domain sockets on supported platforms. All operations on sockets are non-blocking, so servers can handle multiple clients on a single thread. For more general information on socket programming, see [Beej's Guide to Network Programming](https://beej.us/guide/bgnet/html/), which gives a thorough overview in C. There are also example programs in the example directory of the Janet source code which show how to create simple servers and clients.

The `net/` module does not provide any protocol abstractions over sockets - this means no TLS and no HTTP out of the box. Such protocols need to be provided in third-party libraries.

## Generic Stream Type

Most functions dealing with non-blocking IO in Janet will either accept or create an abstract type of `core/stream`. Streams are wrappers around file descriptors on Posix platforms, and HANDLEs on Windows. Most streams provide a number of generic methods such as `:read`, `:write`, and `:chunk` for reading and writing bytes, much like a file - there are many parallels to the `file/` module, but streams do not block and do not support buffering.

In the `net/` module, sockets and servers are both instances of `core/stream`. However, they have different capabilities - for example, you can only call `net/accept` on a server, and only call `net/read` on a socket.

## Clients and Servers

In the following sections, we use "client" to mean a program that initiates communication with another program across a network, the "server", which can respond to this communication (or ignore it).

## TCP (Stream sockets)

Stream sockets provide an ordered, reliable sequence of bytes across a network. However, in order to send messages a connection must be established. These are the most common kind of socket and the default if a socket type is not specified in most functions.

### Client

A TCP client needs to call `net/connect` to get a socket, and then can read from and write to that socket with `net/read` and `net/write`. The third argument to `net/connect` should be `:stream`, although it is optional as stream sockets are the default - the other option is `:datagram`.

``` janet
(with [conn (net/connect "127.0.0.1" "8000" :stream)]
  (printf "Connected to %q!" conn)
  (:write conn "Echo...")
  (print "Wrote to connection...")
  (def res (:read conn 1024))
  (pp res))
```

Because streams support a `:close` method, they can be used as the target of a `with` macro for scoped resource control.

### Server

The `net/` module provides a few ways to create a TCP server, but in all cases a few steps are required.

1.  Create a server value with `net/listen`.
2.  Repeatedly accept connections to the server with `net/accept`.
3.  Handle and eventually close each connection.

There are several functions that bundle different steps together - `net/accept-loop` combines steps 2 and 3 into a single call, while `net/server` can combine steps 1, 2 and 3 into one call. However, the long form way is still very short and is no less expressive.

``` janet
# Create a server on localhost and listen on port 8000.
(def my-server (net/listen "127.0.0.1" "8000"))

# Handle exactly 10 connections 1-by-1
(repeat 10
 (def connection (net/accept my-server))
 (defer (:close connection)
  (net/write connection "Hello from server!")))

# Close server
(:close my-server)
```

In many cases, the programmer wants to handle more than 1 connection at a time. The `ev/` module can be used to great effect here to handle each new connection in a separate fiber, so that the accepting loop can accept the next connection as quickly as possible.

``` janet
# Create a server on localhost and listen on port 8000.
(def my-server (net/listen "127.0.0.1" "8000"))

(defn handler 
  "Handle a connection in a separate fiber."
  [connection]
  (defer (:close connection)
    (def msg (ev/read connection 100))
    (ev/sleep 10)
    (net/write connection (string "Echo: " msg))))

# Handle connections as soon as they arrive
(forever
 (def connection (net/accept my-server))
 (ev/call handler connection))
```

There are many possible variations, but all servers will follow this same basic structure.

## UDP (Datagram sockets)

Datagram sockets provide an out-of-order, fast way to send datagrams across a network. Datagram sockets also provide the benefit of not needing a connection - one can send packets to an address without checking if that address is listening.

### Client

A UDP client will generally create a fake connection to a server with `net/connect`, where the third argument is `:datagram`. The connection is "fake" because datagrams are connection-less, but we can use this connection to encapsulate the remote address of the server. The programmer can then use `net/write` and `net/read` to send and receive datagrams from the server (or `:write` and `:read`).

``` janet
(def conn (net/connect "127.0.0.1" "8009" :datagram))
(:write conn (string/format "%q" (os/cryptorand 16)))
(def x (:read conn 1024))
(pp x)
```

### Server

A Datagram server is a bit simpler than a stream server since there is no need to manage connections. Instead, the program listens for packets with `net/recv-from` and sends packets with `net/send-to`.

``` janet
(def server (net/listen "127.0.0.1" "8009" :datagram))
(while true
  (def buf @"")
  (def who (:recv-from server 1024 buf))
  (printf "got %q from %v, echoing!" buf who)
  (:send-to server who buf))
```

## DNS

Janet uses the Posix C function `getaddrinfo` to look up IP addresses from domain names. This is currently a blocking operation which can be bad in highly concurrent applications. However, this also affords us access to various features supported by the operating system like easy and cross platform IPv4, IPv6, and unix domain socket support.

Functions that do DNS will usually take host and port arguments, where host is a host address and port further specifies the address on the same machine. In IPv4 and IPv6, host should be an IP address or domain name, and port should be a 16-bit number.

### Unix domain sockets

Supporting platforms allow unix domain sockets by accepting `:unix` as the host, and a file name as the port. On linux, abstract unix domain sockets are supported if the port argument begins with "@".

``` janet
# Connect to a unix domain socket
(net/connect :unix "/tmp/my.socket")

# Connect to an abstract unix domain socket (linux only)
(net/connect :unix "@my.socket")
```

## Relationship to the `ev/` module.

All non-blocking operations in the `net/` module avoid blocking by yielding to the event loop. As such, functions in the `ev/` module for manipulating fibers, such as `ev/cancel` will also work on functions in the `net/` module. Similarly, a function that blocks the event loop will prevent any networking code from progressing.

# Process Management

Janet has support for starting, communicating with, and otherwise managing processes primarily via two approaches. One is a simpler synchronous method provided by `os/execute`. Another is a more complex way that gives finer-grained control via `os/spawn` and some other `os/` functions.

The `os/execute` function will be covered first as it is simpler but also because `os/spawn` may be easier to understand once one has a sense of `os/execute`.

## Spawning a Process

Unlike `os/execute`, which returns an exit code (or errors) after the started subprocess completes, `os/spawn` returns a `core/process` value. This value represents a subprocess which may or may not have completed its execution. In contrast to `os/execute`, which "waits" for the subprocess, `os/spawn` does not and it is recommended to explicitly arrange for this "waiting" for resource management and other purposes ("waiting" will be covered in more detail below).

The arguments for `os/spawn` are the same as those of `os/execute`. Again, the required argument, `args`, is a tuple or array representing an invocation of a program with its arguments.

``` janet
# prints: :salutations
# the returned value, proc, is a core/process value
(let [proc (os/spawn ["janet" "-e" "(pp :salutations)"] :p)]
  (type proc)) # => :core/process
```

### `core/process` and `os/proc-wait`

Passing the `core/process` value to the `os/proc-wait` function causes Janet to "wait" for the subprocess to complete execution. This is sometimes referred to as "rejoining" the subprocess.

The main reason for "waiting" is so that the operating system can release resources. Not "waiting" appropriately can lead to resources remaining unreclaimed and this can become a problem for a running system because it may run out of usable resources.

Once "waiting" has completed, the exit code for the subprocess can be obtained via the `:return-code` key. Accessing this key before "waiting" will result in a `nil` value.

``` janet
# prints: :relax
(def proc (os/spawn ["janet" "-e" "(pp :relax)"] :p))

(get proc :return-code) # => nil

(os/proc-wait proc) # => 0

(get proc :return-code) # => 0
```

The `os/proc-wait` function takes a single argument, `proc`, which should be a `core/process` value. The return value is the exit code of the subprocess. If `os/proc-wait` is called more than once for the same `core/process` value it will error.

``` janet
# prints: :sit-up
(def proc (os/spawn ["janet" "-e" "(pp :sit-up)"] :p))

(os/proc-wait proc) # => 0

# prints: cannot wait twice on a process
(try
  (os/proc-wait proc)
  ([e]
    (eprint e))) # => nil
```

Note that the first call to `os/proc-wait` will cause the current fiber to pause execution until the subprocess completes.

### `core/process` keys and the `env` argument

As seen above, once "waiting" for a subprocess has completed, the exit code of a subprocess becomes available via the `:return-code` key. Other information about a subprocess can also be accessed via the keys of an associated `core/process` value such as `:in`, `:out`, and `:err`. On UNIX-like platforms, there is an additional `:pid` key.

The `:in`, `:out`, and `:err` keys for a `core/process` value provide access to the standard input, output, and error of the associated subprocess provided that corresponding choices were made via the `env` dictionary (i.e. table or struct) argument to `os/spawn`. This means that, for example, if there is no key-value pair specified via `:in` in the `env` dictionary, then the standard input of the subprocess will not be programmatically accessible via the associated `core/process`'s `:in` key.

The values associated with the `:in`, `:out`, and `:err` keys of the `env` argument can be `core/file` or `core/stream` values.

``` janet
(def out-file (file/temp))

(type out-file) # => :core/file

(def proc
  (os/spawn ["janet" "-e" `(print "again") (flush)`]
            :p {:out out-file}))

# only standard output of the subprocess is accessible
(proc :in) # => nil
(type (proc :out)) # => :core/stream
(proc :err) # => nil

(os/proc-wait proc) # => 0

(file/seek out-file :set 0)

# prints: again
(print (file/read out-file :all))

(file/close out-file)
```

Note that in the example above, the standard input and error of the subprocess were not accessible -- attempts to access them resulted in `nil` values -- because corresponding keys for the `env` argument were not specified. In contrast, because a key-value pair for `:out` and `out-file` were included in the `env` struct, the standard output of the subprocess could be accessed programmatically.

### `:pipe` and `ev/gather`

For each of the `:in`, `:out`, and `:err` keys of the `env` argument to `os/spawn`, the associated value can be the keyword `:pipe`. This causes `core/stream` values to be used that can be read from and written to for appropriate standard IO of the subprocess.

In order to avoid deadlocks (aka hanging), it's important for data to be transferred between processes in a timely manner. One example of how this can fail is if output redirected to pipes is not read from (sufficiently). In such a situation, pipe buffers might become full and this can prevent a process from completing its writing. That in turn can result in the writing process being unable to finish executing. To keep data flowing appropriately, apply the `ev/gather` macro.

In the following example, `ev/write` and `os/proc-wait` are both run in parallel via `ev/gather`. The `ev/gather` macro runs a number of fibers in parallel (in this case, two) on the event loop and returns the gathered results in an array.

``` janet
(def proc
  (os/spawn ["janet" "-e" "(print (file/read stdin :all))"]
            :p {:in :pipe}))

(ev/gather
  (do
    # leads to printing via subprocess: know thyself
    (ev/write (proc :in) "know thyself")
    (ev/close (proc :in))
    :done)
  (os/proc-wait proc)) # => @[:done 0]
```

### `os/proc-close`

The next example is a slightly modified version of the previous one. It involves adding a third fiber (to `ev/gather`) for reading standard output from the subprocess via `ev/read`.

``` janet
(def proc
  (os/spawn ["janet" "-e" "(print (file/read stdin :all))"]
            :p {:in :pipe :out :pipe}))

(def buf @"")

(ev/gather
  (do
    (ev/write (proc :in) "know thyself")
    (ev/close (proc :in))
    :write-done)
  # hi! i'm new here :)
  (do
    (ev/read (proc :out) :all buf)
    :read-done)
  (os/proc-wait proc)) # => @[:write-done :read-done 0]

(os/proc-close proc) # => nil

buf # => @"know thyself\n"
```

Beware that if pipe streams are not closed soon enough, the process that created them (e.g. the `janet` executable) may run out of file descriptors or handles due to process limits enforced by an operating system.

Note the use of the function `os/proc-close` in the code above. This function takes a `core/process` value and closes all of the unclosed pipes that were created for it via `os/spawn`. In the example above, `(proc :in)` had already been closed explicitly, but `(proc :out)` had not and is thus closed by `os/proc-close`.

The `os/proc-close` function will also attempt to wait on the subprocess associated with the passed `core/process` value if it has not been waited on already. The function's return value is `nil` if waiting was not attempted and otherwise it is the exit code of the subprocess corresponding to the `core/process` value.

### Effects of `:x`

If the `flag` keyword argument contains `x` for an invocation of `os/spawn` and the exit code of the subprocess is non-zero, calling a function such as `os/proc-wait`, `os/proc-close`, and `os/proc-kill` (if invoked to wait) with the subprocess' `core/process` value results in an error.

``` janet
(def proc
  (os/spawn ["janet" "-e" "(os/exit 1)"] :px))

(defn invoke-an-error-raiser
  [proc]
  (def zero-one-or-two
    (-> (os/cryptorand 8)
        math/rng
        (math/rng-int 3)))
  # any of the following should raise an error
  (case zero-one-or-two
    0 (os/proc-wait proc)
    1 (os/proc-close proc)
    2 (os/proc-kill proc true)))

# prints: error
(try
  (invoke-an-error-raiser proc)
  ([_]
    (eprint "error")))
```

## Executing a Process

In the simpler approach using `os/execute`, once the program is started to create a subprocess, the function does not return or error until the subprocess has finished executing. Technically, `os/execute` "waits" on the created subprocess. Further details regarding waiting will be covered when discussing `os/spawn`. The return value for `os/execute` is the exit code of the created subprocess.

#### `args`

The only required argument, `args`, is a tuple or array of strings that represents an invocation of a program along with its arguments.

``` janet
# prints: I drank what?
# also returns 0, the exit code
(os/execute ["janet" "-e" `(print "I drank what?")`] :p) # => 0
```

#### `flags`

If there is a second argument, `flags`, it should be a keyword. `flags` can affect program launching and subprocess execution characteristics.

Note in the example above, `flags` is `:p`, which allows searching the current `PATH` for a binary to execute. If `flags` does not contain `p`, the name of the program must be an absolute path.

If `flags` contains `x`, `os/execute` will raise an error if the subprocess' exit code is non-zero.

``` janet
# prints: non-zero exit code
(try
  (os/execute ["janet" "-e" `(os/exit 1)`] :px)
  ([_]
    (eprint "non-zero exit code")))
```

#### `env`

If `flags` contains `e`, `os/execute` should take a third argument, `env`, a dictionary (i.e. table or struct), mapping environment variable names to values. The subprocess will be started using an environment constructed from `env`. If `flags` does not contain `e`, the current environment is inherited.

``` janet
# prints "SITTING"
# also returns 0
(os/execute ["janet" "-e" `(pp (os/getenv "POSE"))`]
            :pe {"POSE" "SITTING"}) # => 0
```

The `env` dictionary can also contain the keys `:in`, `:out`, and `:err`, which allow redirecting standard IO in the subprocess. The associated values for these keys should be `core/file` values and these should be closed explicitly (e.g. by calling `file/close`) after the subprocess has completed.

Note that the `flags` keyword argument only needs to contain `e` if making use of environment variables. That is, for use of any combination of just `:in`, `:out`, and `:err`, the `flags` keyword does not need to contain `e`.

``` janet
(def of (file/temp))

(os/execute ["janet" "-e" `(print "tada!")`]
            :p {:out of}) # => 0

(file/seek of :set 0)

(file/read of :all) # => @"tada!\n"

(file/close of) # => nil
```

#### Caveat

Although it may appear to be possible to successfully use `core/stream` values with `os/execute` in some cases, it may not work in certain situations (e.g. with another operating system, different programs, varied arguments, phase of the moon, etc.). It is not a reliable choice and is thus not recommended. The `os/spawn` function is better suited for use with `core/stream` values.

# Documentation

Documenting code is an important way to communicate to users how and when to use a particular piece of functionality.

In many languages, documentation is associated with code through convention (e.g. a comment that comes immediately before a function definition describing the function, its parameters and the return value). In contrast, Janet includes first-class support for documentation through the use of docstrings.

## Detecting Docstrings

A docstring is a string that Janet associates with a particular binding in an environment. Janet detects docstrings by looking at the elements in the binding, if a string is located at a particular position, it is used as the docstring.

``` janet
(defn my-function
  "This function adds two to the argument."
  [x]
  (+ x 2))
```

In the above example, Janet treats the string `"This function adds two to the argument."` as the docstring. When creating the binding associated with the symbol `my-function`, Janet will add a key `:doc` with the docstring as its value.

In the case of function and macro definitions, the string that occurs before the tuple of arguments is used as the docstring. In other cases, the string that occurs before the final value is used as the docstring. The string should come after any tags (e.g. `:private`) that are associated with the binding.

``` janet
(def
  my-binding       # the symbol used to name the binding
  :my-tag          # one or more tags that are associated with the binding
  "The docstring"  # the docstring associated with the binding
  42)              # the value associated with the binding
```

## Accessing Docstrings

As described above, docstrings are added to a binding under the `:doc` keyword. The docstrings can be accessed from a binding using the `(dyn)` function and accessing the value associated with `:doc`.

``` janet
(defn my-function
  "This function adds two to the argument."
  [x]
  (+ x 2))

(get (dyn 'my-function) :doc)
```

Note that when a docstring is displayed with `(doc)`, Janet adds additional information to the docstring before displaying it. To use this modified string, wrap the call to `(doc)` in a call to `(with-dyns)`.

``` janet
(def b @"")
(with-dyns [:out b]
  (doc my-function))
```

## Using Long-Strings

Janet provides two literal forms for expressing a strings: ordinary strings (that is, a sequence of characters delimited by the double quote character, `"`) and long-strings (that is, a sequence of characters delimited by one or more backquote characters, `` ` ``).

While either form can be used for docstrings, long-strings have two advantages over ordinary strings. First, new lines are preserved. This makes it simple to write readable strings in code. Second, Janet will automatically removed indentation (so-called "dedenting") for whitespace that appears before the column in which the long-string began. This is best seen with an example.

``` janet
(defn my-second-function
  ``This function adds three to the argument.

  Note that unlike `my-function` this function returns the value as a string.
  ``
  [x]
  (string (+ 3 x)))
```

## Formatting with Markdown

Docstrings are typically read in a plaintext environment. Formatting systems like Markdown are a natural fit for these situations.

Janet's built-in documentation viewer, `(doc)`, understands a subset of Markdown and will indent docstrings that use this subset in an intelligent way. The subset of Markdown includes:

-   top-level paragraphs
-   single-level ordered and unordered lists
-   code blocks

Other Markdown-formatted text (e.g. code spans) are simply treated as ordinary text.

## Adding Docstrings to Modules

In addition to documenting bindings, documentation can be added to a file using `(setdyn)`.

``` janet
# my-module.janet

(setdyn :doc "This is the docstring for my-module")

(defn plus-two [x] (+ x 2))
```

At the REPL, this docstring can be retrieved using the path to the module:

    repl:1:> (import ./my-module)
    @{my-module/plus-two @{:private true} _ @{:value <cycle 0>}}
    repl:2:> (doc ./my-module)


        module (source)
        my-module.janet

        This is the docstring for my-module.


    nil

# Linting

The `janet` binary comes with a built in linter as of version 1.16.1. This allows the compiler to emit warnings that don't always need to stop compilation. Linting is enabled by default at the command line and can be adjusted with the `-x` and `-w` flags.

Linting messages from the compiler contain a linting level, a message, and source code location. There are 3 default levels of linting messages:

-   `:relaxed` - Reserved for serious messages (priority 1)
-   `:normal` - The normal default level for linting messages (priority 2)
-   `:strict` - The linting level reserved for unimportant or nit-picky warnings (priority 3)

Note that the levels of lints may seem backwards, as the levels of the lint are from the perspective of the programmer. For example, a "picky" lint message that was warning the user about a matter of style would only show up if the programmer had \`:strict\` mode enabled for linting. You can also use the priority integers directly for lint levels.

## Deprecation

There is also support for deprecation messages in the compiler to trigger lint warnings if a user attempts to use a deprecated binding. Deprecation here is the process of signaling to users that a function or other binding should not longer be used for new code. Deprecation levels are the same as the linting levels.

``` janet
(defn old-fn 
 :deprecated
 "This function is deprecated"
 [x]
 (* 2 x))

(defn older-fn
 {:deprecated :relaxed}
 "This function is deprecated, and we really don't want you to use it."
 [x]
 (* 2 x))
```

## Lint Warnings and Errors

Whenever Janet code is being executed by the `run-context` function, there are lint thresholds for both errors and warnings. If a lint message has a level equal to or below the error threshold, it will be converted into a compiler error. Otherwise, if the lint message has a level equal to or below the warning threshold, a warning will be printed to `stderr`. Finally, lints above both the error and warning threshold will be ignored.

The error threshold can be set with `(setdyn :lint-error error-threshold)`, and the warning threshold can similarly be set with `(setdyn :lint-warn warn-threshold)`, where threshold values are any of the lint levels (keywords) or an integer. By default, the error threshold is 0 (no lints will cause an error), and the warn threshold is 2 (relaxed and normal lints will cause a warning to print, but strict lints will be ignored). These threshold can also be set at the command line with the `-w` and `-x` flags for the warn and error thresholds respectively.

## Macro Linting

Inside macros, Janet exposes an array used to collect lint messages. A function `maclintf` is provided to help construct error messages if some issue occurs inside a macro. `maclintf` can be used to check arguments and assert that certain invariants are held when invoking a macro.

``` janet
(defmacro my-plus
 "Do addition and hint that the first argument should be a constant number."
 [x y]
 (unless (number? x)
  (maclintf :normal "my-plus should be invoked with a numeric constant as x, got %v" x))
 ~(,+ ,x ,y))
```

Use of `maclintf` over other methods of reporting warnings is preferred as the programmer has the ability to customize how to handle different levels of lint messages. For fatal errors inside the macro, use the `error` function as usual.

# Foreign Function Interface

Starting in version 1.23.0, Janet includes a Foreign Function Interface module on x86-64, non-Windows systems. This lets programmers more easily call into native code without needing to write extensive native bindings in C, which is often very tedious. While the FFI is convenient and quite general, it lacks both the flexibility, safety, and speed of bindings written against the Janet C API. Programmers should be aware of this before choosing FFI bindings over a traditional native module. It is also possible to use a hybrid approach, where some core functionality is exposed via a C extension module, and the majority of an API is bound via FFI.

The FFI Module contains both the low-level primitives to load dynamic libraries (as with `dlopen` on posix systems), get function pointers from those modules, and call those function pointers. On top of this, there is a macro-based abstraction that makes it convenient to declare bindings and is sufficient in most cases.

## Primitive Types

Primitive types in the FFI syntax are specified with keywords, and map directly to primitive type in C. There are a number of aliases for common types, such as the Linux kernel source style aliases for sized integer types. More complex types can be built from these primitive types. On x86-64, long doubles are unsupported.

  Primitive Type   Corresponding C Type
  ---------------- ----------------------
  `:void`          void
  `:bool`          bool
  `:ptr`           void \*
  `:string`        const char \*
  `:float`         float
  `:double`        double
  `:int8`          int8_t
  `:uint8`         uint8_t
  `:int16`         int16_t
  `:uint16`        uint16_t
  `:int32`         int32_t
  `:uint32`        uint32_t
  `:int64`         int64_t
  `:uint64`        uint64_t
  `:size`          size_t
  `:ssize`         ptrdiff_t
  `:r32`           float
  `:r64`           double
  `:s8`            int8_t
  `:u8`            uint8_t
  `:s16`           int16_t
  `:u16`           uint16_t
  `:s32`           int32_t
  `:u32`           uint32_t
  `:s64`           int64_t
  `:char`          char
  `:short`         short
  `:int`           int
  `:long`          long
  `:byte`          uint8_t
  `:uchar`         uint8_t
  `:ushort`        unsigned short
  `:uint`          unsigned int
  `:ulong`         unsigned long

All primitive types with the exception of `:void`, `:bool`, `:ptr`, and `:string` are numeric types. 64 bit integer types can also be mapped to Janet's 64 bit integers if the `int/` module is enabled. The void type can only be used as a return value, and bool maps to either Janet `true` or Janet `false`. The `:string` type will map a Janet string to a `const char *` and vice-versa.

The `:ptr` type is the most flexible, catch-all type. All bytes sequence types, raw pointers, nil and abstract types can be converted to raw pointers (NULL is mapped to nil). If the native function will mutate data in the pointer, be sure not to pass in strings, symbols and keywords, as these are expected to be immutable. Buffers can be mutated freely. Functions returning pointers (either directly or in a struct) will return raw, opaque pointers. Data in the pointer can be inspected with `ffi/read` if needed.

## Structs

FFI struct types (not to be confused with Janet structs) can be created with the `ffi/struct` function. All `ffi/` functions that take type arguments will implicitly create structs if passed tuples for convenience, but if you are going to reuse a struct definition, it is recommended to create the struct explicitly. Otherwise, multiple copies of identical struct definitions will be allocated.

Struct creation simply takes all of the types inside the struct in layout order; elements are not named. However, this is sufficient for interfacing with libraries and reduces overhead when mapping to Janet values.

``` janet
(def my-struct (ffi/struct :int :int :ptr))
# Maps to the following in C:
# struct my_struct {
#   int a;
#   int b;
#   void *c;
# }
```

Packed structs are also supported, either for all struct members or for individual members. To specify a single member as packed, precede the member type with the keyword `:pack`. To indicate that all members of the struct should be packed, include `:pack-all` somewhere in the struct definition.

``` janet
(ffi/size (ffi/struct :char :int)) # -> 8
(ffi/size (ffi/struct :char :pack :int)) # -> 5
```

C structs map to Janet tuples - that is, to pass a struct to an FFI function, pass in a tuple, and struct-returning functions will return tuples. To map C structs to other types (such as a Janet struct), you must do the conversion manually.

## Array Types

Array types are defined with a Janet array of one or two elements - the first element is the type of array elements, and the optional second element is the number of elements in the array. If there is no second element, the type is a 0 element array which can be used to implement flexible array members as defined in C99.

(Although a zero-length has a size of zero, it has a required alignment so needs to be included in struct definitions.)

``` janet
(ffi/size @[:int 10]) # -> 40
(ffi/size @[:int 0]) # -> 0
(ffi/size [:char]) # -> 1
(ffi/size [:char @[:int]]) # -> 4
```

## Using Buffers - `ffi/write` and `ffi/read`

While primitive types and nested struct types will be converted to and from Janet values automatically, the FFI will not dereference pointers for you as a general rule, with the exception of returning string types. You also cannot use the common C idiom of converting between arrays and pointers as needed since Janet values are not laid out in memory as any C ABI specifies. To pass a pointer to a struct or array of values to a native FFI function, one must use `ffi/write` to write Janet values to a buffer. That buffer can then be passed as a `:ptr` type to a function.

``` janet
(ffi/context "./mylib.so")
(def my-type (ffi/struct :char @[:int 4]))
(ffi/defbind takes_a_pointer :void [a :ptr])
(def buf (ffi/write my-type [100 [0 1 2 3]]))
(takes_a_pointer buf)
```

When using buffers in this manner, keep in mind that pointers written to the buffer cannot be followed by the garbage collector. Is up to the programmer to ensure such pointers do not become invalid by either keeping explicit references to these values or (temporarily) turning off the garbage collector.

The inverse of this process is dereferencing a returned pointer. `ffi/read` takes either a byte sequence, an abstract type, or a raw pointer and extracts the data at that address into Janet values.

``` janet
(ffi/context "./mylib.so")
(def my-type (ffi/struct :char @[:int 4]))
(ffi/defbind returns_a_pointer :ptr [])
(def pointer (returns_a_pointer))
(pp (ffi/read my-type pointer))
```

## Getting Function Pointers and Calling Them

The FFI module can use any opaque pointer as a function pointer, and while usually you will be loading functions from native modules loaded with `ffi/native`, you can use pointer values obtained from anywhere in your program. Of course, if these pointers are not actually C function pointers, your program will likely crash.

To load a dynamic library (.so) file, use `(ffi/native path-to-lib)`. This will return an abstract type that can be used to look up symbols. You can pass `nil` as the path to return the current binary's symbols. The function `(ffi/lookup native-module symbol-name)` is then used to get pointers from the shared object.

Once you have a function pointer, you will still need a function signature to call the function. Function signatures are created with `ffi/signature calling-convention return-type & args)`. Since certain functions may use calling conventions besides the default, you may specify the convention, such as `:sysv64`, or use `:default` to use the default calling convention on your system. As of version 1.23.0, `:sysv64` is the only supported calling convention. Not all systems and operating systems will support all calling conventions. Varargs are not supported.

Once you have both a function pointer and a function signature, you can finally make a call to your function with `(ffi/call function-pointer function-signature & arguments)` You will probably want to save the function pointer and signature rather than recalculate them on each use.

``` janet
(def self-symbols (ffi/native))
(def memcpy (ffi/lookup self-symbols "memcpy"))
(def signature (ffi/signature :default :ptr :ptr :ptr :size))

# Example usage of our memcpy binding
(def buffer1 @"aaaa")
(def buffer2 @"bbbb")
(ffi/call memcpy signature buffer1 buffer2 4)
(print buffer1) # prints bbbb
```

## High-Level API - `ffi/context` and `ffi/defbind`.

Using the low-level api to manually load dynamic libraries can get rather tedious, so the FFI module has a few macros and functions to make it easier. The function `ffi/context` is used to select a native module that subsequent bindings will refer to. `ffi/defbind` will then lookup function pointers, create signature values, and create Janet wrappers around ffi/call for you. The memcpy example from above would look like so with the high level api:

``` janet
(ffi/context nil)
(ffi/defbind memcpy :ptr
  [dest :ptr src :ptr n :size])

(def buffer1 @"aaaa")
(def buffer2 @"bbbb")
(memcpy buffer1 buffer2 4)
(print buffer1) # prints bbbb
```

This code uses `ffi/native`, `ffi/lookup`, `ffi/signature`, `ffi/call` behind the scenes, and you can mix and match the `ffi/defbind` macro with explicit bindings.

## Callbacks

One limitation of Janet's FFI module is passing function pointers to C functions, such as in `qsort`. This is unsupported in the general case, as it requires runtime generation of machine code. Instead, callback functions must be written in C. Often, a C library will allow setting some kind of user data, which will then be passed back when the callback is invoked by the library. One could put a `JanetFunction *` into that user data slot and have a common "trampoline" native function that can be a sort of universal callback that would call that userdata parameter it received as a JanetFunction. While this is far from general, it is effective in many cases, and so the `ffi/module` provides one such function pointer out of the box with `ffi/trampoline`.

## GTK Example

One good use for FFI bindings are interfacing with GUI libraries. For example, one could be building a standalone binary that could detect available GUI libraries on the host system, and use FFI bindings to interact with the host GUI framework that was detected. Below is an example of what FFI with GTK might look like using the high-level, macro based abstraction with `ffi/context` and `ffi/defbind`.

``` janet
(ffi/context "/usr/lib/libgtk-3.so" :lazy true)

(ffi/defbind
  gtk-application-new :ptr
  [title :string flags :uint])

(ffi/defbind
  g-signal-connect-data :ulong
  [a :ptr b :ptr c :ptr d :ptr e :ptr f :int])

(ffi/defbind
  g-application-run :int
  [app :ptr argc :int argv :ptr])

(ffi/defbind
  gtk-application-window-new :ptr
  [a :ptr])

(ffi/defbind
  gtk-button-new-with-label :ptr
  [a :ptr])

(ffi/defbind
  gtk-container-add :void
  [a :ptr b :ptr])

(ffi/defbind
  gtk-widget-show-all :void
  [a :ptr])

(ffi/defbind
  gtk-button-set-label :void
  [a :ptr b :ptr])

(def cb (delay (ffi/trampoline :default)))

(defn on-active
  [app]
  (def window (gtk-application-window-new app))
  (def btn (gtk-button-new-with-label "Click Me!"))
  (g-signal-connect-data btn "clicked" (cb)
                         (fn [btn] (gtk-button-set-label btn "Hello World"))
                         nil 1)
  (gtk-container-add window btn)
  (gtk-widget-show-all window))

(defn main
  [&]
  (def app (gtk-application-new "org.janet-lang.example.HelloApp" 0))
  (g-signal-connect-data app "activate" (cb) on-active nil 1)
  # manually build an array with ffi/write
  (g-application-run app 0 nil))
```

# Core functions

What every Janet program has, from Janet's own documentation strings.

## `%`

Function: `(% & xs)`

Returns the remainder of dividing the first value of xs by each remaining value.

## `%=`

Macro: `(%= x & ns)`

Shorthand for (set x (% x ;ns)).

## `*`

Function: `(* & xs)`

Returns the product of all elements in xs. If xs is empty, returns 1.

## `*=`

Macro: `(*= x & ns)`

Shorthand for (set x (\* x ;ns)).

## `*args*`

Dynamic binding: `(dyn :args)`

Dynamic bindings that will contain command line arguments at program start.

## `*current-file*`

Dynamic binding: `(dyn :current-file)`

Bound to the name of the currently compiling file.

## `*debug*`

Dynamic binding: `(dyn :debug)`

Enables a built in debugger on errors and other useful features for debugging in a repl.

## `*defdyn-prefix*`

Dynamic binding: `(dyn :defdyn-prefix)`

Optional namespace prefix to add to keywords declared with `defdyn`. Use this to prevent keyword collisions between dynamic bindings.

## `*doc-color*`

Dynamic binding: `(dyn :doc-color)`

Whether or not to colorize documentation printed with `doc-format`.

## `*doc-width*`

Dynamic binding: `(dyn :doc-width)`

Width in columns to print documentation printed with `doc-format`.

## `*err*`

Dynamic binding: `(dyn :err)`

Where error printing prints output to.

## `*err-color*`

Dynamic binding: `(dyn :err-color)`

Whether or not to turn on error coloring in stacktraces and other error messages.

## `*executable*`

Dynamic binding: `(dyn :executable)`

Name of the interpreter executable used to execute this program. Corresponds to `argv[0]` in the call to `int main(int argc, char **argv);`.

## `*exit*`

Dynamic binding: `(dyn :exit)`

When set, will cause the current context to complete. Can be set to exit from repl (or file), for example.

## `*exit-value*`

Dynamic binding: `(dyn :exit-value)`

Set the return value from `run-context` upon an exit.

## `*ffi-context*`

Dynamic binding: `(dyn :ffi-context)`

Current native library for `ffi/defbind` and other settings

## `*flychecking*`

Dynamic binding: `(dyn :flychecking)`

Check if the current form is being evaluated inside `flycheck`. Will be `true` while flychecking.

## `*lint-error*`

Dynamic binding: `(dyn :lint-error)`

The current lint error level. The error level is the lint level at which compilation will exit with an error and not continue.

## `*lint-levels*`

Dynamic binding: `(dyn :lint-levels)`

A table of keyword alias to numbers denoting a lint level. Can be used to provided custom aliases for numeric lint levels.

## `*lint-warn*`

Dynamic binding: `(dyn :lint-warn)`

The current lint warning level. The warning level is the lint level at which an error will be printed but compilation will continue as normal.

## `*macro-form*`

Dynamic binding: `(dyn :macro-form)`

Inside a macro, is bound to the source form that invoked the macro

## `*macro-lints*`

Dynamic binding: `(dyn :macro-lints)`

Bound to an array of lint messages that will be reported by the compiler inside a macro. To indicate an error or warning, a macro author should use `maclintf`.

## `*module-cache*`

Dynamic binding: `(dyn :module-cache)`

Dynamic binding for overriding `module/cache`

## `*module-loaders*`

Dynamic binding: `(dyn :module-loaders)`

Dynamic binding for overriding `module/loaders`

## `*module-loading*`

Dynamic binding: `(dyn :module-loading)`

Dynamic binding for overriding `module/loading`

## `*module-make-env*`

Dynamic binding: `(dyn :module-make-env)`

Dynamic binding for creating new environments for `import`, `require`, and `dofile`. Overrides `make-env`.

## `*module-paths*`

Dynamic binding: `(dyn :module-paths)`

Dynamic binding for overriding `module/paths`

## `*optimize*`

Dynamic binding: `(dyn :optimize)`

Set optimization level for the the `compile` function. Default is 0, and higher integer levels will enable more optimization.

## `*out*`

Dynamic binding: `(dyn :out)`

Where normal print functions print output to.

## `*peg-grammar*`

Dynamic binding: `(dyn :peg-grammar)`

The implicit base grammar used when compiling PEGs. Any undefined keywords found when compiling a peg will use lookup in this table (if defined).

## `*pretty-format*`

Dynamic binding: `(dyn :pretty-format)`

Format specifier for the `pp` function

## `*profilepath*`

Dynamic binding: `(dyn :profilepath)`

Path to profile file loaded when starting up the repl.

## `*redef*`

Dynamic binding: `(dyn :redef)`

When set, allow dynamically rebinding top level defs. Will slow generated code and is intended to be used for development.

## `*repl-prompt*`

Dynamic binding: `(dyn :repl-prompt)`

Allow setting a custom prompt at the default REPL. Not all REPLs will respect this binding.

## `*syspath*`

Dynamic binding: `(dyn :syspath)`

Path of directory to load system modules from.

## `*task-id*`

Dynamic binding: `(dyn :task-id)`

When spawning a thread or fiber, the task-id can be assigned for concurrency control.

## `+`

Function: `(+ & xs)`

Returns the sum of all xs. If xs is empty, return 0.

## `++`

Macro: `(++ x)`

Increments the var x by 1.

## `+=`

Macro: `(+= x & ns)`

Shorthand for (set x (+ x ;ns)).

## `-`

Function: `(- & xs)`

Returns the difference of xs. If xs is empty, returns 0. If xs has one element, returns the negative value of that element. Otherwise, returns the first element in xs minus the sum of the rest of the elements.

## `--`

Macro: `(-- x)`

Decrements the var x by 1.

## `-=`

Macro: `(-= x & ns)`

Shorthand for (set x (- x ;ns)).

## `->`

Macro: `(-> x & forms)`

Threading macro. Inserts x as the second value in the first form in `forms`, and inserts the modified first form into the second form in the same manner, and so on. Useful for expressing pipelines of data.

## `->>`

Macro: `(->> x & forms)`

Threading macro. Inserts x as the last value in the first form in `forms`, and inserts the modified first form into the second form in the same manner, and so on. Useful for expressing pipelines of data.

## `-?>`

Macro: `(-?> x & forms)`

Short circuit threading macro. Inserts x as the second value in the first form in `forms`, and inserts the modified first form into the second form in the same manner, and so on. The pipeline will return nil if an intermediate value is nil. Useful for expressing pipelines of data.

## `-?>>`

Macro: `(-?>> x & forms)`

Short circuit threading macro. Inserts x as the last value in the first form in `forms`, and inserts the modified first form into the second form in the same manner, and so on. The pipeline will return nil if an intermediate value is nil. Useful for expressing pipelines of data.

## `/`

Function: `(/ & xs)`

Returns the quotient of xs. If xs is empty, returns 1. If xs has one value x, returns the reciprocal of x. Otherwise return the first value of xs repeatedly divided by the remaining values.

## `/=`

Macro: `(/= x & ns)`

Shorthand for (set x (/ x ;ns)).

## `<`

Function: `(< & xs)`

Check if xs is in ascending order. Returns a boolean.

## `<=`

Function: `(<= & xs)`

Check if xs is in non-descending order. Returns a boolean.

## `=`

Function: `(= & xs)`

Check if all values in xs are equal. Returns a boolean.

## `>`

Function: `(> & xs)`

Check if xs is in descending order. Returns a boolean.

## `>=`

Function: `(>= & xs)`

Check if xs is in non-ascending order. Returns a boolean.

## `abstract?`

Function: `(abstract? x)`

Check if x is an abstract type.

## `accumulate`

Function: `(accumulate f init x)`

Similar to `reduce`, but accumulates successive results of applying `f` into a new array. The last element in the array is what would be the return value from `reduce`. The `init` value is not added directly as the first value of the new array, i.e. the returned array will have the same number of elements as `x`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `accumulate2`

Function: `(accumulate2 f x)`

The 2-argument version of `accumulate`. Instead of taking an explicit initial value, the first value of `x` is used instead. If `x` is empty, returns an empty array.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `all`

Function: `(all pred x & xs)`

Apply `pred` to values of `x`. Return true if all results are truthy; if any result is falsey, stop applying `pred` and return the result.

Also functions variadically, i.e. takes additional arguments, with suitable changes to the arity of `pred`. `pred` is called with both values from `x` and additional arguments, and only as many times as the length of the shortest of `x` and each element of `xs`. If `x` or any element of `xs` is empty, returns true.

`x` and elements of `xs` can be values of type bytes, indexed, dictionary, fiber, or abstract with suitable `get` and `next` methods.

## `all-bindings`

Function: `(all-bindings &opt env local)`

Get all symbols available in an environment. Defaults to the current fiber's environment. If `local` is truthy, will not show inherited bindings (from prototype tables).

## `all-dynamics`

Function: `(all-dynamics &opt env local)`

Get all dynamic bindings in an environment. Defaults to the current fiber's environment. If `local` is truthy, will not show inherited bindings (from prototype tables).

## `and`

Macro: `(and & forms)`

Evaluates to the last argument if all preceding elements are truthy, otherwise evaluates to the first falsey argument.

## `any?`

Function: `(any? x)`

Evaluates to the last element of `x` if all preceding elements are falsey, `nil` if `x` is empty, or otherwise to the first truthy element.

`x` can be a bytes, indexed. dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `apply`

Function: `(apply f & args)`

Applies a function f to a variable number of arguments. Each element in args is used as an argument to f, except the last element in args, which is expected to be an array or a tuple. Each element in this last argument is then also pushed as an argument to f.

## `array`

Function: `(array & xs)`

Creates and returns an array that contains values from `xs`.

## `array?`

Function: `(array? x)`

Check if x is an array.

## `as->`

Macro: `(as-> x as & forms)`

Thread forms together, replacing `as` in `forms` with the value of the previous form. The first form is the value x. Returns the last value.

## `as-macro`

Macro: `(as-macro f & args)`

Use a function or macro literal `f` as a macro. This allows any function to be used as a macro. Inside a quasiquote, the idiom `(as-macro ,my-custom-macro arg1 arg2...)` can be used to avoid unwanted variable capture of `my-custom-macro`.

## `as?->`

Macro: `(as?-> x as & forms)`

Thread forms together, replacing `as` in `forms` with the value of the previous form. The first form is the value x. If any intermediate values are falsey, return nil; otherwise, returns the last value.

## `asm`

Function: `(asm assembly &opt flags)`

Returns a new function that is the compiled result of the assembly. The syntax for the assembly can be found on the Janet website, and should correspond to the return value of disasm. Will throw an error on invalid assembly. Supports a keyword `flags` to control assembly. The only supported flag is `:o`, which will optimize bytecode automatically.

## `assert`

Macro: `(assert x &opt err)`

Throw an error if x is not truthy. Will not evaluate `err` if x is truthy.

## `assertf`

Macro: `(assertf x fmt & args)`

Convenience macro that combines `assert` and `string/format`.

## `bad-compile`

Function: `(bad-compile msg macrof where &opt line col)`

Default handler for a compile error.

## `bad-parse`

Function: `(bad-parse p where)`

Default handler for a parse error.

## `band`

Function: `(band & ns)`

Returns bit-wise and of all values in `ns`; integers only.

## `blshift`

Function: `(blshift n & shifts)`

Returns the value of integer `n` bit shifted left by the sum of all values in `shifts`; integers only.

## `bnot`

Function: `(bnot n)`

Returns bit-wise inverse of integer `n`.

## `boolean?`

Function: `(boolean? x)`

Check if x is a boolean.

## `bor`

Function: `(bor & ns)`

Returns bit-wise or of all values in `ns`; integers only.

## `brshift`

Function: `(brshift n & shifts)`

Returns the value of integer `n` bit shifted right by the sum of all values in `shifts`; integers only.

## `brushift`

Function: `(brushift n & shifts)`

Returns the value of integer `n` bit shifted right by the sum of all values in `shifts`; integers only. The sign of `n` is not preserved, so for positive shifts the return value is always be positive.

## `buffer`

Function: `(buffer & xs)`

Creates a buffer by concatenating the elements of `xs` together. If an element is not a byte sequence, it is converted to bytes via `describe`. Returns the new buffer.

## `buffer?`

Function: `(buffer? x)`

Check if x is a buffer.

## `bxor`

Function: `(bxor & ns)`

Returns bit-wise xor of all values in `ns`; integers only.

## `bytes?`

Function: `(bytes? x)`

Check if x is a string, symbol, keyword, or buffer.

## `cancel`

Function: `(cancel fib err)`

Resume a fiber `fib` but have it immediately raise an error. This enables unwinding a pending fiber. Returns same result as `resume`.

## `case`

Macro: `(case dispatch & clauses)`

Select the body that equals the `dispatch` value. When `clauses` has an odd number of elements, the last is the default expression. If no match is found, returns nil.

## `catseq`

Macro: `(catseq head & body)`

Similar to `loop`, but concatenates each element from the loop body into an array and returns that. See `loop` for details.

## `cfunction?`

Function: `(cfunction? x)`

Check if x is a cfunction.

## `chr`

Macro: `(chr c)`

Convert a string of length 1 to its byte (ascii) value at compile time.

## `cli-main`

Function: `(cli-main args)`

Entrance for the Janet CLI tool. Call this function with the command line arguments as an array or tuple of strings to invoke the CLI interface.

## `cmp`

Function: `(cmp x y)`

Returns -1 if x is strictly less than y, 1 if y is strictly greater than x, and 0 otherwise. To return 0, x and y must be the exact same type.

## `comment`

Macro: `(comment &)`

Ignores the body of the comment.

## `comp`

Function: `(comp & functions)`

Takes multiple functions and returns a function that is the composition of those functions.

## `compare`

Function: `(compare x y)`

Polymorphic compare. Returns -1, 0, 1 for x \< y, x = y, x > y respectively. Differs from the primitive comparators in that it first checks to see whether either x or y implement a `compare` method which can compare x and y. If so, it uses that method. If not, it delegates to the primitive comparators.

## `compare<`

Function: `(compare< & xs)`

Equivalent of `<` but using polymorphic `compare` instead of primitive comparator.

## `compare<=`

Function: `(compare<= & xs)`

Equivalent of `<=` but using polymorphic `compare` instead of primitive comparator.

## `compare=`

Function: `(compare= & xs)`

Equivalent of `=` but using polymorphic `compare` instead of primitive comparator.

## `compare>`

Function: `(compare> & xs)`

Equivalent of `>` but using polymorphic `compare` instead of primitive comparator.

## `compare>=`

Function: `(compare>= & xs)`

Equivalent of `>=` but using polymorphic `compare` instead of primitive comparator.

## `compif`

Macro: `(compif cnd tru &opt fals)`

Check the condition `cnd` at compile time -- if truthy, compile `tru`, else compile `fals`.

## `compile`

Function: `(compile ast &opt env source lints)`

Compiles an abstract syntax tree `ast` into a function. Returns a new function and does not modify `ast`. If compilation fails, returns an error struct with keys `:line`, `:column`, and `:error`. If a table `env` is given, specifies the environment of the fiber used during compilation. Optional argument `source` is a string or keyword that is a source path for better errors. If a `lints` array is given, linting messages will be appended to the array. Each message will be a tuple of the form `[level line col message]`.

## `complement`

Function: `(complement f)`

Returns a function that is the complement to the argument.

## `comptime`

Macro: `(comptime x)`

Evals x at compile time and returns the result. Similar to a top level unquote.

## `compwhen`

Macro: `(compwhen cnd & body)`

Check the condition `cnd` at compile time -- if truthy, compile `(upscope ;body)`, else compile nil.

## `cond`

Macro: `(cond & clauses)`

Evaluates conditions sequentially until the first true condition is found, and then executes the corresponding body. If there are an odd number of forms, and no forms are matched, the last expression is executed. If there are no matches, returns nil.

## `coro`

Macro: `(coro & body)`

A wrapper for making fibers that may yield multiple values (coroutine). Same as `(fiber/new (fn [] ;body) :yi)`.

## `count`

Function: `(count pred x & xs)`

Count the number of values in `x` for which applying `pred` yields a truthy value.

Also functions variadically, i.e. takes additional arguments, with suitable changes to the arity of `pred`. `pred` is called with both values from `x` and additional arguments, and only as many times as the length of the shortest of `x` and each element of `xs`. If `x` or any element of `xs` is empty, returns 0.

`x` and elements of `xs` can be values of type bytes, indexed, dictionary, fiber, or abstract with suitable `get` and `next` methods.

## `curenv`

Function: `(curenv &opt n)`

Get the current environment table. Same as `(fiber/getenv (fiber/current))`. If `n` is provided, gets the nth prototype of the environment table.

## `debug`

Function: `(debug &opt x)`

Throws a debug signal that can be caught by a parent fiber and used to inspect the running state of the current fiber. Returns the value passed in by resume.

## `debugger`

Function: `(debugger fib &opt level)`

Run a repl-based debugger on a fiber `fib`. Optionally pass in a level to differentiate nested debuggers.

## `debugger-env`

Table.

An environment that contains dot prefixed functions for debugging.

## `debugger-on-status`

Function: `(debugger-on-status env &opt level is-repl)`

Create a function that can be passed to `run-context`'s `:on-status` argument that will drop into a debugger on errors. The debugger will only start on abnormal signals if the env table has the `:debug` dyn set to a truthy value.

## `dec`

Function: `(dec x)`

Returns x - 1.

## `deep-not=`

Function: `(deep-not= x y)`

Like `not=`, but mutable types (arrays, tables, buffers) are considered equal if they have identical structure. Much slower than `not=`.

## `deep=`

Function: `(deep= x y)`

Like `=`, but mutable types (arrays, tables, buffers) are considered equal if they have identical structure. Much slower than `=`.

## `def-`

Macro: `(def- name & more)`

Define a private value that will not be exported.

## `default`

Macro: `(default sym val)`

Define a default value for an optional argument. Expands to `(def sym :shadow (if (= nil sym) val sym))`.

## `default-peg-grammar`

Table.

The default grammar used for pegs. This grammar defines several common patterns that should make it easier to write more complex patterns.

## `defdyn`

Macro: `(defdyn alias & more)`

Define an alias for a keyword that is used as a dynamic binding. The alias is a normal, lexically scoped binding that can be used instead of a keyword to prevent typos. `defdyn` does not set dynamic bindings or otherwise replace `dyn` and `setdyn`. The alias \*must\* start and end with the `*` character, usually called "earmuffs".

## `defer`

Macro: `(defer form & body)`

Run `form` unconditionally after `body`, even if the body throws an error. Will also run `form` if a user signal 0-4 is received.

## `defglobal`

Function: `(defglobal name value)`

Dynamically create a global def.

## `defmacro`

Macro: `(defmacro name & more)`

Define a macro.

## `defmacro-`

Macro: `(defmacro- name & more)`

Define a private macro that will not be exported.

## `defn`

Macro: `(defn name & more)`

Define a function. Equivalent to `(def name (fn name [args] ...))`.

## `defn-`

Macro: `(defn- name & more)`

Define a private function that will not be exported.

## `delay`

Macro: `(delay & forms)`

Lazily evaluate a series of expressions. Returns a function that returns the result of the last expression. Will only evaluate the body once, and then memoizes the result.

## `describe`

Function: `(describe x)`

Returns a string that is a human-readable description of `x`. For indexed, dictionary, fiber, pointer, and some abstract types, the string returned contains a pointer value from which the identity of `x` can be determined.

## `dictionary?`

Function: `(dictionary? x)`

Check if x is a table or struct.

## `disasm`

Function: `(disasm func &opt field)`

Returns assembly that could be used to compile the given function. func must be a function, not a c function. Will throw on error on a badly typed argument. If given a field name, will only return that part of the function assembly. Possible fields are:

\* :arity - number of required and optional arguments. \* :min-arity - minimum number of arguments function can be called with. \* :max-arity - maximum number of arguments function can be called with. \* :vararg - true if function can take a variable number of arguments. \* :structarg - true if function can take a variable number of arguments using the &keys option. \* :namedargs - if function can take a variable number of arguments using the &named option, this will be the number of named arguments. \* :bytecode - array of parsed bytecode instructions. Each instruction is a tuple. \* :source - name of source file that this function was compiled from. \* :name - name of function. \* :slotcount - how many virtual registers, or slots, this function uses. Corresponds to stack space used by function. \* :symbolmap - all symbols and their slots. \* :constants - an array of constants referenced by this function. \* :sourcemap - a mapping of each bytecode instruction to a line and column in the source file. \* :environments - an internal mapping of which enclosing functions are referenced for bindings. \* :defs - other function definitions that this function may instantiate.

## `distinct`

Function: `(distinct xs)`

Returns an array of the deduplicated values in `xs`.

## `div`

Function: `(div & xs)`

Returns the floored division of xs. If xs is empty, returns 1. If xs has one value x, returns the reciprocal of x. Otherwise return the first value of xs repeatedly divided by the remaining values.

## `doc`

Macro: `(doc &opt what)`

Shows documentation for `what` or lists binding names. If `what` is a symbol, shows documentation for that symbol. If `what` is a string, shows all lexical and dynamic binding names in the current environment containing the string. If `what` is not provided, shows all binding names.

## `doc*`

Function: `(doc* &opt sym)`

Get the documentation for a symbol in a given environment. Function form of `doc`.

## `doc-format`

Function: `(doc-format str &opt width indent colorize)`

Reformat a docstring to wrap a certain width. Docstrings can either be plaintext or a subset of markdown. This allows a long single line of prose or formatted text to be a well-formed docstring. Returns a buffer containing the formatted text.

## `doc-of`

Function: `(doc-of x)`

Searches all loaded modules in module/cache for a given binding and prints out its documentation. This does a search by value instead of by name. Returns nil.

## `dofile`

Function: `(dofile path &named exit env source expander evaluator read parser)`

Evaluate a file, file path, or stream and return the resulting environment. :env, :expander, :source, :evaluator, :read, and :parser are passed through to the underlying `run-context` call. If `exit` is true, any top level errors will trigger a call to `(os/exit 1)` after printing the error.

## `drop`

Function: `(drop n ind)`

Drop the first `n` elements in an indexed or bytes type. Returns a new tuple or string instance, respectively. If `n` is negative, drops the last `n` elements instead.

## `drop-until`

Function: `(drop-until pred ind)`

Same as `(drop-while (complement pred) ind)`.

## `drop-while`

Function: `(drop-while pred ind)`

Given a predicate, remove elements from an indexed or bytes type that satisfy the predicate, and abort on first failure. Returns a new tuple or string, respectively.

## `dyn`

Function: `(dyn key &opt dflt)`

Get a dynamic binding value for `key`. If no binding found, returns `dflt` (or nil).

## `each`

Macro: `(each binding x & body)`

Loop over each value in `x` with each value of `x` bound to `binding` with destructuring support. Returns `nil`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `eachk`

Macro: `(eachk binding x & body)`

Loop over each key in `x` with each key bound to `binding` with destructuring support. Returns `nil`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with a suitable `next` method.

## `eachp`

Macro: `(eachp binding x & body)`

Loop over each (key, value) pair in `x` with each pair bound to `binding` with destructuring support. Returns `nil`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `edefer`

Macro: `(edefer form & body)`

Run `form` after `body` in the case that body terminates abnormally (an error or user signal 0-4). Otherwise, return last form in `body`.

## `eflush`

Function: `(eflush)`

Flush `(dyn :err stderr)` if it is a file, otherwise do nothing.

## `empty?`

Function: `(empty? iter)`

Check if an iterable, `iter`, is empty.

## `env-lookup`

Function: `(env-lookup env)`

Creates a forward lookup table for unmarshalling from an environment `env`. To create a reverse lookup table, use `invert` to swap keys and values in the returned table.

## `eprin`

Function: `(eprin & xs)`

Same as `prin`, but uses `(dyn :err stderr)` instead of `(dyn :out stdout)`.

## `eprinf`

Function: `(eprinf fmt & xs)`

Like `eprintf` but with no trailing newline.

## `eprint`

Function: `(eprint & xs)`

Same as `print`, but uses `(dyn :err stderr)` instead of `(dyn :out stdout)`.

## `eprintf`

Function: `(eprintf fmt & xs)`

Prints output formatted as if with `(string/format fmt ;xs)` to `(dyn :err stderr)` with a trailing newline.

## `error`

Function: `(error e)`

Throws an error e that can be caught and handled by a parent fiber.

## `errorf`

Function: `(errorf fmt & args)`

A combination of `error` and `string/format`. Equivalent to `(error (string/format fmt ;args))`.

## `eval`

Function: `(eval form &opt env)`

Evaluates a form in the current environment. If more control over the environment is needed, use `run-context`. Optionally pass in an `env` table with available bindings.

## `eval-string`

Function: `(eval-string str &opt env)`

Evaluates a string in the current environment. If more control over the environment is needed, use `run-context`. Optionally pass in an `env` table with available bindings.

## `even?`

Function: `(even? x)`

Check if x is even.

## `every?`

Function: `(every? x)`

Evaluates to the last element of `x` if all preceding elements are truthy, true if `x` is empty, or otherwise to the first falsey element.

`x` can be a bytes, indexed. dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `extreme`

Function: `(extreme order args)`

Returns the most extreme value in `args` based on the function `order`. `order` should take two values and return true or false (a comparison). Returns nil if `args` is empty.

## `false?`

Function: `(false? x)`

Check if x is false.

## `fiber-fn`

Macro: `(fiber-fn flags & body)`

A wrapper for making fibers. Same as `(fiber/new (fn [] ;body) flags)`.

## `fiber?`

Function: `(fiber? x)`

Check if x is a fiber.

## `filter`

Function: `(filter pred x)`

Given a predicate, take only elements from `x` for which `(pred element)` is truthy. Returns a new array.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `find`

Function: `(find pred x &opt dflt)`

Find the first value in `x` that satisfies `pred`. If not found, return `dflt` if given, or `nil` otherwise.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `find-index`

Function: `(find-index pred x &opt dflt)`

Find the index of `x` for which `pred` is true. If not found, return `dflt` if provided, or `nil` otherwise.

`x` can be a bytes, indexed, dictionary, or abstract type with suitable `get` and `next` methods.

## `first`

Function: `(first x)`

Get the first value in `x`.

If `x` is a non-empty bytes or indexed type value, return the first element.

If `x` is a fiber, return the fiber's last value or `nil` if there isn't one yet.

If `x` is an abstract type value with a `get` method, call the method with a key of `0`.

In all other cases, return `nil`.

## `flatten`

Function: `(flatten ind)`

Returns a depth-first traversal of an indexed type `ind` as a new array.

## `flatten-into`

Function: `(flatten-into into ind)`

Appends the depth-first traversal of an indexed type `ind` into a given array `into`. Returns `into`.

## `flush`

Function: `(flush)`

Flush `(dyn :out stdout)` if it is a file, otherwise do nothing.

## `flycheck`

Function: `(flycheck path &keys kwargs)`

Check a file for errors without running the file. Found errors will be printed to stderr in the usual format. Top level functions and macros that have the metadata `:flycheck` will also be evaluated during flychecking. For full control, the `:flycheck` metadata can also be a function that takes 4 arguments - `thunk`, `source`, `env`, and `where`, the same as the `:evaluator` argument to `run-context`. Other arguments to `flycheck` are the same as `dofile`. Returns nil.

## `for`

Macro: `(for i start stop & body)`

Do a C-style for-loop for side effects. Returns nil.

## `forever`

Macro: `(forever & body)`

Evaluate body forever in a loop, or until a break statement.

## `forv`

Macro: `(forv i start stop & body)`

Do a C-style for-loop for side effects. The iteration variable `i` can be mutated in the loop, unlike normal `for`. Returns nil.

## `freeze`

Function: `(freeze x)`

Freeze an object (make it immutable) and do a deep copy, making child values also immutable. Closures, fibers, and abstract types will not be recursively frozen, but all other types will.

## `frequencies`

Function: `(frequencies x)`

Returns a table of occurrences of each value in `x`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with `get` and `next` methods.

## `from-pairs`

Function: `(from-pairs ps)`

Takes a sequence of pairs and creates a table from each pair. It is the inverse of `pairs` on a table. Returns a new table.

## `function?`

Function: `(function? x)`

Check if x is a function (not a cfunction).

## `gccollect`

Function: `(gccollect)`

Run the garbage collector to free unreachable values.

## `gcinterval`

Function: `(gcinterval)`

Returns the integer number of bytes to allocate before running an iteration of garbage collection.

## `gcsetinterval`

Function: `(gcsetinterval interval)`

Set an integer number of bytes to allocate before running garbage collection. Low values for interval will be slower but use less memory. High values will be faster but use more memory. Set to 0 to disable automatic collection.

## `generate`

Macro: `(generate head & body)`

Create a generator expression using the `loop` syntax. Returns a fiber that yields all values inside the loop in order. See `loop` for details.

## `gensym`

Function: `(gensym)`

Returns a new symbol that is unique across the runtime. This means it will not collide with any already created symbols during compilation, so it can be used in macros to generate automatic bindings.

## `geomean`

Function: `(geomean x)`

Returns the geometric mean of the values of `x`. If empty, returns `math/nan`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `get`

Function: `(get x key &opt dflt)`

Get the value mapped to `key` in `x`. Returns `dflt` or `nil` if `key` is not found. Similar to `in`, but will not throw an error if `key` is invalid for `x`. However, if `x` is an abstract type, its getter may throw an error.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with a suitable `get` method.

## `get-in`

Function: `(get-in x ks &opt dflt)`

Use the keys `ks` to look up a nested value in `x`. If a value is not found, will return `dflt` if provided, or `nil` otherwise.

`x` can be a suitable indexed, dictionary, or abstract type with a `get` method.

`ks` can be an indexed or abstract type with `get` and `next` methods.

## `getline`

Function: `(getline &opt prmpt buf env)`

Reads a line of input into a buffer (including the newline character) showing a prompt `prmpt` if specified. Optional argument `buf` specifies a buffer; if not set, a new buffer is created. Provide an optional environment table `env` for auto-complete. Returns the modified buffer. Use this function to implement a simple interface for a terminal program.

## `getproto`

Function: `(getproto dict)`

Get the prototype of a dictionary `dict`. Returns `nil` if `dict` has no prototype.

## `group-by`

Function: `(group-by f x)`

Group values of `x` by a function `f` and put the results into a new table. The keys of the table are the distinct return values from calling `f` on the values of `x`. The values of the table are arrays of all values of `x` for which `f` called on the value equals that corresponding key.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `has-key?`

Function: `(has-key? x key)`

Check if `x` maps `key` to a non-nil value.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with a suitable `get` method.

## `has-value?`

Function: `(has-value? x value)`

Checks if `x` contains `value`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `hash`

Function: `(hash value)`

Gets a hash for any value. The hash is an integer can be used as a cheap hash function for all values. If two values are strictly equal, then they will have the same hash value.

## `idempotent?`

Function: `(idempotent? x)`

Check if x is a value that evaluates to itself when compiled.

## `identity`

Function: `(identity x)`

A function that returns its argument.

## `if-let`

Macro: `(if-let bindings tru &opt fal)`

Make multiple bindings, and if all are truthy, evaluate the `tru` form. If any are false or nil, evaluate the `fal` form. Bindings have the same syntax as the `let` macro.

## `if-not`

Macro: `(if-not condition then &opt else)`

Shorthand for `(if (not condition) else then)`.

## `if-with`

Macro: `(if-with [binding ctor dtor] truthy &opt falsey)`

Similar to `with`, but if binding is false or nil, evaluates the falsey path. Otherwise, evaluates the truthy path. In both cases, `ctor` is bound to binding.

## `import`

Macro: `(import path & args)`

Import a module. First requires the module, and then merges its symbols into the current environment, prepending a given prefix as needed. (use the :as or :prefix option to set a prefix). If no prefix is provided, use the name of the module as a prefix. One can also use "`:export true`" to re-export the imported symbols. If "`:exit true`" is given as an argument, any errors encountered at the top level in the module will cause `(os/exit 1)` to be called. Dynamic bindings will NOT be imported. Use :fresh with a truthy value to bypass the module cache. Use `:only [foo bar baz]` to only import select bindings into the current environment.

## `import*`

Function: `(import* path & args)`

Function form of `import`. Same parameters, but the path and other symbol parameters should be strings instead.

## `in`

Function: `(in x key &opt dflt)`

Get value in `x` at `key`. For bytes and indexed types, `key` must be a non-negative integer in bounds or an error is raised. For dictionaries `key` must be a non-nil value and if not found, will return `dflt` if provided or `nil` otherwise.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with a suitable `get` method.

## `inc`

Function: `(inc x)`

Returns x + 1.

## `index-of`

Function: `(index-of val x &opt dflt)`

Find the first key associated with a value `val` in `x`, acting like a reverse lookup. Will not look at dictionary prototypes. If not found, return `dflt` if given, or `nil` otherwise.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `indexed?`

Function: `(indexed? x)`

Check if x is an array or tuple.

## `int?`

Function: `(int? x)`

Check if x can be exactly represented as a 32 bit signed two's complement integer.

## `interleave`

Function: `(interleave & xs)`

Returns an array of the values of each element of `xs`, interleaved. If the elements of `xs` do not all have the same number of values, the shortest element of `xs` determines the number of values from each element of `xs` that are contained in the returned array.

Each element of `xs` can be a bytes, indexed, fiber, or abstract type with suitable `get` and `next` methods.

## `interpose`

Function: `(interpose val x)`

Returns an array of the values of `x` separated by `val`.

`x` can be a bytes, indexed, fiber or abstract type with suitable `get` and `next` methods.

## `invert`

Function: `(invert x)`

Returns a table where the keys of `x` are the values, and the values are the keys. If multiple keys in `x` are mapped to the same value, only one of those values will become a key in the returned table.

`x` can be a bytes, indexed, dictionary, or abstract type with a suitable `next` method.

## `juxt`

Macro: `(juxt & funs)`

Macro form of `juxt*`. Same behavior but more efficient.

## `juxt*`

Function: `(juxt* & funs)`

Returns the juxtaposition of functions. In other words, `((juxt* a b c) x)` evaluates to `[(a x) (b x) (c x)]`.

## `keep`

Function: `(keep pred x & xs)`

Given a predicate `pred`, return a new array containing the truthy results of applying `pred` to each value in `x`.

Also functions variadically, i.e. takes additional arguments, with suitable changes to the arity of `pred`. `pred` is called with both values from `x` and additional arguments, and only as many times as the length of the shortest of `x` and each element of `xs`. If `x` or any element of `xs` is empty, returns an empty array.

`x` and elements of `xs` can be values of type bytes, indexed, dictionary, fiber, or abstract with suitable `get` and `next` methods.

## `keep-syntax`

Function: `(keep-syntax before after)`

Creates a tuple with the tuple type and sourcemap of `before` but the elements of `after`. If either one of its arguments is not a tuple, returns `after` unmodified. Useful to preserve syntactic information when transforming an ast in macros.

## `keep-syntax!`

Function: `(keep-syntax! before after)`

Like `keep-syntax`, but if `after` is an array, it is coerced into a tuple. Useful to preserve syntactic information when transforming an ast in macros.

## `keys`

Function: `(keys x)`

Get the keys of `x` as an array.

`x` can be a bytes, indexed, dictionary, or abstract type with a suitable `next` method.

## `keyword`

Function: `(keyword & xs)`

Creates a keyword by concatenating the elements of `xs` together. If an element is not a byte sequence, it is converted to bytes via `describe`. Returns the new keyword.

## `keyword?`

Function: `(keyword? x)`

Check if x is a keyword.

## `kvs`

Function: `(kvs dict)`

Takes a table or struct and returns a new array of key value pairs like `@[k v k v ...]`.

## `label`

Macro: `(label name & body)`

Set a label point that is lexically scoped. `name` should be a symbol that will be bound to the label.

## `last`

Function: `(last x)`

Get the final element from `x`.

`x` can be a bytes, indexed, or abstract type value with suitable `get` and `length` methods.

## `length`

Function: `(length x)`

Returns the length or count of `x` as an integer. Returns are guaranteed to be in constant time except for abstract types. For dictionaries, returns the number of key-value pairs.

`x` can be a bytes, indexed, dictionary, or abstract type with a suitable `length` method.

## `lengthable?`

Function: `(lengthable? x)`

Check if x is a bytes, indexed, or dictionary.

## `let`

Macro: `(let bindings & body)`

Create a scope and bind values to symbols. Each pair in `bindings` is assigned as if with `def`, and the body of the `let` form returns the last value.

## `load-image`

Function: `(load-image image)`

The inverse operation to `make-image`. Returns an environment.

## `load-image-dict`

Table.

A table used in combination with `unmarshal` to unmarshal byte sequences created by `make-image`, such that `(load-image bytes)` is the same as `(unmarshal bytes load-image-dict)`.

## `loop`

Macro: `(loop head & body)`

A general purpose loop macro. This macro is similar to the Common Lisp `loop` macro, although intentionally much smaller in scope.

The first argument, `head`, should be a tuple that contains a sequence of either bindings or conditionals. A binding is a sequence of three values that define something to loop over. Bindings are written in the format:

binding :verb object/expression

where `binding` is a binding as passed to `def`, `:verb` is one of a set of keywords, and `object` is any expression. Each subsequent binding creates a nested loop within the loop created by the previous binding.

The available verbs are:

\* `:iterate` -- repeatedly evaluate and bind to the expression while it is truthy.

\* `:range` -- loop over a range. The object should be a two-element tuple with a start and end value, and an optional positive step. The range is half open, \[start, end).

\* `:range-to` -- same as `:range`, but the range is inclusive \[start, end].

\* `:down` -- loop over a range, stepping downwards. The object should be a two-element tuple with a start and end value, and an optional positive step size. The range is half open, \[start, end).

\* `:down-to` -- same as `:down`, but the range is inclusive \[start, end].

\* `:keys` -- iterate over the keys in a bytes, indexed, dictionary, fiber, or abstract type with a suitable `next` method.

\* `:pairs` -- iterate over the key-value pairs as tuples in a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

\* `:in` -- iterate over the values in a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

`loop` also accepts conditionals to refine the looping further. Conditionals are of the form:

:modifier argument

where `:modifier` is one of a set of keywords, and `argument` is keyword-dependent. `:modifier` can be one of:

\* `:while expression` -- breaks from the current loop if `expression` is falsey.

\* `:until expression` -- breaks from the current loop if `expression` is truthy.

\* `:let bindings` -- defines bindings inside the current loop as passed to the `let` macro.

\* `:before form` -- evaluates a form for a side effect before the next inner loop.

\* `:after form` -- same as `:before`, but the side effect happens after the next inner loop.

\* `:repeat n` -- repeats the next inner loop `n` times.

\* `:when condition` -- only evaluates the current loop body when `condition` is truthy.

\* `:unless condition` -- only evaluates the current loop body when `condition` is falsey.

The `loop` macro always evaluates to `nil`.

## `macex`

Function: `(macex x &opt on-binding)`

Expand macros completely. `on-binding` is an optional callback for whenever a normal symbolic binding is encountered. This allows macros to easily see all bindings used by their arguments by calling `macex` on their contents. The binding itself is also replaced by the value returned by `on-binding` within the expanded macro.

## `macex1`

Function: `(macex1 x &opt on-binding)`

Expand macros in a form, but do not recursively expand macros. See `macex` docs for info on `on-binding`.

## `maclintf`

Function: `(maclintf level fmt & args)`

When inside a macro, call this function to add a linter warning. Takes a `fmt` argument like `string/format`, which is used to format the message.

## `make-env`

Function: `(make-env &opt parent)`

Create a new environment table. The new environment will inherit bindings from the parent environment, but new bindings will not pollute the parent environment.

## `make-image`

Function: `(make-image env)`

Create an image from an environment returned by `require`. Returns the image source as a string.

## `make-image-dict`

Table.

A table used in combination with `marshal` to marshal code (images), such that `(make-image x)` is the same as `(marshal x make-image-dict)`.

## `map`

Function: `(map f x & xs)`

Map a function `f` over every value in `x` and return an array of results.

Also functions variadically, i.e. takes additional arguments, with suitable changes to the arity of `f`. `f` is called with both values from `x` and additional arguments, and only as many times as the length of the shortest of `x` and each element of `xs`. If `x` or any element of `xs` is empty, returns an empty array.

`x` and elements of `xs` can be values of type bytes, indexed, dictionary, fiber, or abstract with suitable `get` and `next` methods.

## `mapcat`

Function: `(mapcat f x & xs)`

Map a function `f` over every value in `x` and use `array/concat` to concatenate the results.

Also functions variadically, i.e. takes additional arguments, with suitable changes to the arity of `f`. `f` is called with both values from `x` and additional arguments, and only as many times as the length of the shortest of `x` and each element of `xs`. If `x` or any element of `xs` is empty, returns an empty array.

`x` and elements of `xs` can be values of type bytes, indexed, dictionary, fiber, or abstract with suitable `get` and `next` methods.

## `marshal`

Function: `(marshal x &opt rev-lookup buf no-cycles)`

Marshal a value, `x`, into a buffer and return the buffer. The buffer can then later be unmarshalled to reconstruct the initial value. Optionally, pass in a table, `rev-lookup`, to specify aliased values to not marshal. Then a forward lookup table can be used to recover the original value when unmarshalling. If optional argument `buf` is provided, marshal into and return that instead. The optional `no-cycles` parameter will make `unmarshal` faster if it is known that there are no cycles; will error if there are cycles.

## `match`

Macro: `(match x & cases)`

Pattern matching. Match an expression `x` against any number of cases. Each case is a pattern to match against, followed by an expression to evaluate to if that case is matched. Legal patterns are:

\* symbol -- a pattern that is a symbol will match anything, binding `x`'s value to that symbol.

\* array or bracket tuple -- an array or bracket tuple will match only if all of its elements match the corresponding elements in `x`. Use `& rest` at the end of an array or bracketed tuple to bind all remaining values to `rest`.

\* table or struct -- a table or struct will match if all values match with the corresponding values in `x`.

\* tuple -- a tuple pattern will match if its first element matches, and the following elements are treated as predicates and are true.

\* `_` symbol -- the last special case is the `_` symbol, which is a wildcard that will match any value without creating a binding.

While a symbol pattern will ordinarily match any value, the pattern `(@ <sym>)`, where `<sym>` is any symbol, will attempt to match `x` against a value already bound to `<sym>`, rather than matching and rebinding it.

Any other value pattern will only match if it is equal to `x`. Quoting a pattern with `'` will also treat the value as a literal value to match against.

## `max`

Function: `(max & args)`

Returns the numeric maximum of the arguments.

## `max-of`

Function: `(max-of args)`

Returns the numeric maximum of the argument sequence.

## `mean`

Function: `(mean x)`

Returns the mean of the values of `x`. If empty, returns `math/nan`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `memcmp`

Function: `(memcmp a b &opt len offset-a offset-b)`

Compare memory. Takes two byte sequences `a` and `b`, and return 0 if they have identical contents, a negative integer if a is less than b, and a positive integer if a is greater than b. Optionally take a length and offsets to compare slices of the bytes sequences.

## `merge`

Function: `(merge & dicts)`

Merges multiple dictionaries into one new table. If a key appears in more than one dictionary in `dicts` then later values replace any previous ones. Returns the new table.

## `merge-into`

Function: `(merge-into tab & dicts)`

Merges multiple dictionaries into table `tab`. If a key appears in more than one dictionary in `dicts`, then later values replace any previous ones. Returns `tab`.

## `merge-module`

Function: `(merge-module target source &opt prefix export only)`

Merge a module source into the `target` environment with a `prefix`, as with the `import` macro. This lets users emulate the behavior of `import` with a custom module table. If `export` is truthy, then merged functions are not marked as private. Returns the modified target environment. If a tuple or array `only` is passed, only merge keys in `only`.

## `min`

Function: `(min & args)`

Returns the numeric minimum of the arguments.

## `min-of`

Function: `(min-of args)`

Returns the numeric minimum of the argument sequence.

## `mod`

Function: `(mod & xs)`

Returns the result of applying the modulo operator on the first value of xs with each remaining value. `(mod x 0)` is defined to be `x`.

## `nan?`

Function: `(nan? x)`

Check if x is NaN.

## `nat?`

Function: `(nat? x)`

Check if x can be exactly represented as a non-negative 32 bit signed two's complement integer.

## `native`

Function: `(native path &opt env)`

Load a native module from the given path. The path must be an absolute or relative path on the file system, and is usually a .so file on Unix systems, and a .dll file on Windows. Returns an environment table that contains functions and other values from the native module.

## `neg?`

Function: `(neg? x)`

Check if x is less than 0.

## `next`

Function: `(next x &opt key)`

Gets the next key in `x`. Can be used to iterate through the keys of `x` in an unspecified order. Keys are guaranteed to be seen only once per iteration if `x` is not mutated during iteration. If `key` is `nil`, returns the first key. If `nil` is returned, there are no more keys to iterate through.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with a suitable `next` method.

## `nil?`

Function: `(nil? x)`

Check if x is nil.

## `not`

Function: `(not x)`

Returns the boolean inverse of x.

## `not=`

Function: `(not= & xs)`

Check if any values in xs are not equal. Returns a boolean.

## `number?`

Function: `(number? x)`

Check if x is a number.

## `odd?`

Function: `(odd? x)`

Check if x is odd.

## `one?`

Function: `(one? x)`

Check if x is equal to 1.

## `or`

Macro: `(or & forms)`

Evaluates to the last argument if all preceding elements are falsey, otherwise evaluates to the first truthy element.

## `pairs`

Function: `(pairs x)`

Return an array of tuples of the key-value pairs of `x`. For bytes and indexed types, the integer indices are considered the keys.

`x` can be a bytes, indexed, dictionary, or abstract type with suitable `get` and `in` methods.

## `parse`

Function: `(parse str)`

Parse a string and return the first value. For complex parsing, such as for a repl with error handling, use the parser api.

## `parse-all`

Function: `(parse-all str)`

Parse a string and return all parsed values. For complex parsing, such as for a repl with error handling, use the parser api.

## `partial`

Function: `(partial f & more)`

Partial function application.

## `partition`

Function: `(partition n x)`

Partition the values of `x` into tuples of size `n`. Returns a new array.

`n` should be a non-negative integer.

`x` can be a bytes, indexed, fiber, or abstract type with suitable `get` and `next` methods.

## `partition-by`

Function: `(partition-by f x)`

Partition values of `x` by a function `f`. Partitions split when `f` applied to a value changes result when iterating to the next value of `x`. Returns a new array of arrays.

`x` can be a bytes, indexed, fiber, or abstract type with suitable `get` and `next` methods.

## `pos?`

Function: `(pos? x)`

Check if x is greater than 0.

## `postwalk`

Function: `(postwalk f form)`

Do a post-order traversal of a data structure and call `(f x)` on every visitation.

## `pp`

Function: `(pp x)`

Pretty-print to stdout or `(dyn *out*)`. The format string used is `(dyn *pretty-format* "%q")`.

## `prewalk`

Function: `(prewalk f form)`

Similar to `postwalk`, but do pre-order traversal.

## `prin`

Function: `(prin & xs)`

Same as `print`, but does not add trailing newline.

## `prinf`

Function: `(prinf fmt & xs)`

Like `printf` but with no trailing newline.

## `print`

Function: `(print & xs)`

Print values to the console (standard out). Value are converted to strings if they are not already. After printing all values, a newline character is printed. Use the value of `(dyn :out stdout)` to determine what to push characters to. Expects `(dyn :out stdout)` to be either a core/file or a buffer. Returns nil.

## `printf`

Function: `(printf fmt & xs)`

Prints output formatted as if with `(string/format fmt ;xs)` to `(dyn :out stdout)` with a trailing newline.

## `product`

Function: `(product x)`

Returns the product of the values of `x`. If `x` is empty, returns 1.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `prompt`

Macro: `(prompt tag & body)`

Set up a checkpoint that can be returned to. `tag` should be a value that is used in a `return` statement, like a keyword.

## `propagate`

Function: `(propagate x fib)`

Propagate a signal from a fiber `fib` to the current fiber and set the last value of the current fiber to `x`. The signal value is then available as the status of the current fiber. The resulting stack trace from the current fiber will include frames from `fib`. If `fib` is in a state that can be resumed, resuming the current fiber will first resume `fib`. This function can be used to re-raise an error without losing the original stack trace.

## `protect`

Macro: `(protect & body)`

Evaluate expressions, while capturing any errors. Evaluates to a tuple of two elements. The first element is true if successful, false if an error, and the second is the return value or error.

## `put`

Function: `(put x key val)`

Associate `key` with `val` for mutable `x`. Arrays and buffers only accept non-negative integer keys, and will expand if an out of bounds value is provided. For an array, extra space will be filled with `nil`s, while for buffers, 0 bytes are used instead. For a table, putting a key that is in the table prototype will hide the association defined by the prototype, but will not mutate the prototype table. Putting a `nil` value into a table will remove the table's corresponding association. Returns `x`.

## `put-in`

Function: `(put-in x ks val)`

Use the keys `ks` to put a value `val` into a nested spot in `x`. Missing spots will be replaced with tables. Returns `x` modified.

`x` can be a suitable array, table or abstract type with `get` and `put` methods.

`ks` can be an indexed or abstract type with suitable `get` and `length` methods.

## `quit`

Function: `(quit &opt value)`

Tries to exit from the current repl or run-context. Does not always exit the application. Works by setting the :exit dynamic binding to true. Passing a non-nil `value` here will cause the outer run-context to return that value.

## `range`

Function: `(range & args)`

Create an array of values \[start, end) with a given step. With one argument, returns a range \[0, end). With two arguments, returns a range \[start, end). With three, returns a range with optional step size.

## `reduce`

Function: `(reduce f init x)`

Also know as fold-left in many languages, this function transforms `x` by successively applying a function `f` to values from `x` and an updating "accumulator" value. `f` is a function of 2 arguments, `(f acc v)`, where `acc` starts as `init` and `v` is the next value in `x`. `f` returns a value that will be used as `acc` in the next call to `f`. The ultimate return value is that of the final call to `f`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `reduce2`

Function: `(reduce2 f x)`

The 2-argument version of `reduce`. Instead of taking an explicit initial value, the first value of `x` is used instead. If `x` is empty, returns `nil`.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `repeat`

Macro: `(repeat n & body)`

Evaluate body n times. If n is negative, body will be evaluated 0 times. Evaluates to nil.

## `repl`

Function: `(repl &opt chunks onsignal env parser read)`

Run a repl. The first parameter is an optional function to call to get a chunk of source code that should return nil for end of file. The second parameter is a function that is called when a signal is caught. One can provide an optional environment table to run the repl in, as well as an optional parser or read function to pass to `run-context`.

## `require`

Function: `(require path & args)`

Require a module with the given name. Will search all of the paths in `module/paths`. Returns the new environment returned from compiling and running the file.

## `resume`

Function: `(resume fib &opt x)`

Resume a new or suspended fiber `fib` and optionally pass in a value `x` to `fib` that is then returned to the last yield in the case of a pending fiber, or the argument to the dispatch function in the case of a new fiber. Returns either the return result of `fib`'s dispatch function, or the value from the next yield call in `fib`.

## `return`

Function: `(return to &opt value)`

Return to a prompt point.

## `reverse`

Function: `(reverse x)`

Reverses the order of the values in `x`. If `x` is a bytes type, returns a buffer, otherwise returns an array.

`x` can be a bytes, indexed, fiber, or abstract type with suitable `get` and `next` methods.

## `reverse!`

Function: `(reverse! x)`

Reverses the order of the values in `x` and returns it mutated.

`x` can be a buffer, array, or abstract type with suitable `get`, `length`, and `put` methods.

## `root-env`

Table.

The root environment used to create environments with (make-env).

## `run-context`

Function: `(run-context opts)`

Run a context. This evaluates expressions in an environment, and encapsulates parsing, compilation, and evaluation. Takes a dictionary `opts` with the following options:

\* `:env` -- environment to compile against; default is the current environment.

\* `:chunks` -- callback to read into a buffer; default is `getline`.

\* `:on-status` -- callback when a value is evaluated; default is `debug/stacktrace`.

\* `:on-compile-error` -- callback when compilation fails; default is `bad-compile`.

\* `:on-compile-warning` -- callback for any linting error; default is `warn-compile`.

\* `:on-parse-error` -- callback when parsing fails; default is `bad-parse`.

\* `:fiber-flags` -- flags to wrap the compilation fiber with; default is `:ia`.

\* `:evaluator` -- callback that executes thunks; signature is `(evaluator thunk source env where)`.

\* `:source` -- source path for better errors (use keywords for non-paths); default is `:<anonymous>`.

\* `:parser` -- custom parser that implements the same interface as Janet's built-in parser.

\* `:read` -- function to get the next form; signature is `(read env source)`; overrides all parsing.

\* `:expander` -- function that is called on each top-level form before being compiled.

Returns `(in env :exit-value env)` when complete.

## `sandbox`

Function: `(sandbox & forbidden-capabilities)`

Disable feature sets to prevent the interpreter from using certain system resources. Once a feature is disabled, there is no way to re-enable it. Capabilities can be:

\* :all - disallow all (except IO to stdout, stderr, and stdin) \* :asm - disallow calling `asm` and `disasm` functions. \* :chroot - disallow calling `os/posix-chroot` \* :compile - disallow calling `compile`. This will disable a lot of functionality, such as `eval`. \* :env - disallow reading and write env variables \* :exit - disallow calling `os/exit` or otherwise early exiting the process in trivial ways. \* :ffi - disallow FFI (recommended if disabling anything else) \* :ffi-define - disallow loading new FFI modules and binding new functions \* :ffi-jit - disallow calling `ffi/jitfn` \* :ffi-use - disallow using any previously bound FFI functions and memory-unsafe functions. \* :fs - disallow access to the file system \* :fs-read - disallow read access to the file system \* :fs-temp - disallow creating temporary files \* :fs-write - disallow write access to the file system \* :hrtime - disallow high-resolution timers \* :locale - disallow `os/setlocale` \* :modules - disallow load dynamic modules (natives) \* :net - disallow network access \* :net-connect - disallow making outbound network connections \* :net-listen - disallow accepting inbound network connections \* :sandbox - disallow calling this function \* :signal - disallow adding or removing signal handlers \* :subprocess - disallow running subprocesses \* :threads - disallow spawning threads with `ev/thread`. Certain helper threads may still be spawned. \* :unmarshal - disallow calling the `unmarshal` function.

## `scan-number`

Function: `(scan-number str &opt base)`

Parse a number from a byte sequence and return that number, either an integer or a real. The number must be in the same format as numbers in janet source code. Will return nil on an invalid number. Optionally provide a base - if a base is provided, no radix specifier is expected at the beginning of the number.

## `seq`

Macro: `(seq head & body)`

Similar to `loop`, but accumulates the loop body into an array and returns that. See `loop` for details.

## `setdyn`

Function: `(setdyn key val)`

Set a dynamic binding for `key` to `val`. Returns `val`.

## `short-fn`

Macro: `(short-fn arg &opt name)`

Shorthand for `fn`. Arguments are given as `$n`, where `n` is the 0-indexed argument of the function. `$` is also an alias for the first (index 0) argument. The `$&` symbol will make the anonymous function variadic if it appears in the body of the function, and can be combined with positional arguments.

## `signal`

Function: `(signal what x)`

Raise a signal with payload x. `what` can be an integer from 0 through 7 indicating user(0-7), or one of:

\* :ok \* :error \* :debug \* :yield \* :user(0-7) \* :interrupt \* :await

## `slice`

Function: `(slice x &opt start end)`

Extract a sub-range of `x`. Sub-ranges may be specified via optional arguments `start` and `end` as in `string/slice`.

If `x` is a bytes or abstract type with a suitable `bytes` method, returns a string.

If `x` is an indexed type, returns a tuple.

## `slurp`

Function: `(slurp path)`

Read all data from a file with name `path` and then close the file.

## `some`

Function: `(some pred x & xs)`

Returns `nil` if applying `pred` to every value in `x` results in only falsey values, otherwise returns the first truthy result encountered.

Also functions variadically, i.e. takes additional arguments, with suitable changes to the arity of `f`. `f` is called with both values from `x` and additional arguments, and only as many times as the length of the shortest of `x` and each element of `xs`. If `x` or any element of `xs` is empty, returns `nil`.

`x` and elements of `xs` can be values of type bytes, indexed, dictionary, fiber, or abstract with suitable `get` and `next` methods.

## `sort`

Function: `(sort x &opt before?)`

Sorts `x` in-place, and returns it. Uses quick-sort and is not a stable sort. If a `before?` comparator function is provided, sorts elements using that, otherwise uses `<`.

`x` can be a buffer, array, or abstract type with suitable `get`, `put`, and `length` methods.

## `sort-by`

Function: `(sort-by f x)`

Sorts `x` in-place by calling a function `f` on each element and comparing the results with `<`.

`x` can be a buffer, array, or abstract type with suitable `get`, `put`, and `length` methods.

## `sorted`

Function: `(sorted ind &opt before?)`

Returns a new sorted array based on an indexed type `ind`. If a `before?` comparator function is provided, sorts elements using that, otherwise uses `<`.

## `sorted-by`

Function: `(sorted-by f ind)`

Returns a new sorted array based on an indexed type `ind`. Comparison is done by invoking a function `f` on each element and comparing the results with `<`.

## `spit`

Function: `(spit path bytes &opt mode)`

Write `bytes` to a file at `path`. Can optionally append to the file.

## `stderr`

Core/file.

The standard error file.

## `stdin`

Core/file.

The standard input file.

## `stdout`

Core/file.

The standard output file.

## `string`

Function: `(string & xs)`

Creates a string by concatenating the elements of `xs` together. If an element is not a byte sequence, it is converted to bytes via `describe`. Returns the new string.

## `string?`

Function: `(string? x)`

Check if x is a string.

## `struct`

Function: `(struct & ksvs)`

Creates and returns a new struct from a variadic number of keys and values `ksvs`, k1, v1, k2, v2, k3, v3, ... If `ksvs` has an odd number of elements, an error will be thrown.

## `struct?`

Function: `(struct? x)`

Check if x is a struct.

## `sum`

Function: `(sum x)`

Returns the sum of the values of `x`. If `x` is empty, returns 0.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `symbol`

Function: `(symbol & xs)`

Creates a symbol by concatenating the elements of `xs` together. If an element is not a byte sequence, it is converted to bytes via `describe`. Returns the new symbol.

## `symbol?`

Function: `(symbol? x)`

Check if x is a symbol.

## `table`

Function: `(table & ksvs)`

Creates and returns a new table from a variadic number of keys and values `ksvs`, k1, v1, k2, v2, k3, v3, ... If `ksvs` has an odd number of elements, an error will be thrown.

## `table?`

Function: `(table? x)`

Check if x is a table.

## `tabseq`

Macro: `(tabseq head key-body & value-body)`

Similar to `loop`, but accumulates key value pairs into a table. See `loop` for details.

## `take`

Function: `(take n ind)`

Take the first n elements of a fiber, indexed or bytes type. Returns a new array, tuple or string, respectively. If `n` is negative, takes the last `n` elements instead.

## `take-until`

Function: `(take-until pred ind)`

Same as `(take-while (complement pred) ind)`.

## `take-while`

Function: `(take-while pred ind)`

Given a predicate, take only elements from a fiber, indexed, or bytes type that satisfy the predicate, and abort on first failure. Returns a new array, tuple, or string, respectively.

## `thaw`

Function: `(thaw ds)`

Thaw an object (make it mutable) and do a deep copy, making child values also mutable. Closures, fibers, and abstract types will not be recursively thawed, but all other types will.

## `thaw-keep-keys`

Function: `(thaw-keep-keys ds)`

Similar to `thaw`, but do not modify table or struct keys.

## `toggle`

Macro: `(toggle value)`

Set a value to its boolean inverse. Same as `(set value (not value))`.

## `trace`

Function: `(trace func)`

Enable tracing on a function. Returns the function.

## `tracev`

Macro: `(tracev x)`

Print to stderr a value and a description of the form that produced that value. Evaluates to x.

## `true?`

Function: `(true? x)`

Check if x is true.

## `truthy?`

Function: `(truthy? x)`

Check if x is truthy.

## `try`

Macro: `(try body catch)`

Try something and catch errors. `body` is any expression, and `catch` should be a form, the first element of which is a tuple. This tuple should contain a binding for errors and an optional binding for the fiber wrapping the body. Returns the result of `body` if no error, or the result of `catch` if an error.

## `tuple`

Function: `(tuple & xs)`

Creates and returns a tuple that contains values from `xs`.

## `tuple?`

Function: `(tuple? x)`

Check if x is a tuple.

## `type`

Function: `(type x)`

Returns the type of `x` as a keyword. `x` is one of:

\* :number \* :nil \* :boolean \* :fiber \* :string \* :symbol \* :keyword \* :array \* :tuple \* :table \* :struct \* :buffer \* :function \* :cfunction \* :pointer

or another keyword for an abstract type.

## `unless`

Macro: `(unless condition & body)`

Shorthand for `(when (not condition) ;body)`.

## `unmarshal`

Function: `(unmarshal buf &opt lookup)`

Unmarshal a value from a buffer, `buf`. Optionally provide a table, `lookup`, to allow for aliases to be resolved. Returns the value unmarshalled from `buf`.

## `untrace`

Function: `(untrace func)`

Disables tracing on a function. Returns the function.

## `update`

Function: `(update x key f & args)`

For a given key in `x`, replace its associated value with the result of applying `f` to that value. If `args` are provided, they will be passed along to `f` as well. Returns updated `x`.

`x` can be a buffer, array, table, or suitable abstract type with `get` and `put` methods.

## `update-in`

Function: `(update-in x ks f & args)`

Update a value in `x`. Looks into a nested spot in `x` identified by the keys `ks` and replaces the value found there with `f` applied to that value and any values passed and available in `args`. Missing spots will be replaced with tables and `f` is passed `nil` instead of a found value. Returns `x` modified.

`x` can be a suitable array, table or abstract type with `get` and `put` methods.

`ks` can be an indexed or abstract type with suitable `get` and `length` methods.

## `use`

Macro: `(use & modules)`

Similar to `import`, but imported bindings are not prefixed with a module identifier. Can also import multiple modules in one shot.

## `values`

Function: `(values x)`

Get the values of `x` as an array.

`x` can be a bytes, indexed, dictionary, fiber, or abstract type with suitable `get` and `next` methods.

## `var-`

Macro: `(var- name & more)`

Define a private var that will not be exported.

## `varfn`

Macro: `(varfn name & body)`

Create a function that can be rebound. `varfn` has the same signature as `defn`, but defines functions in the environment as vars. If a var `name` already exists in the environment, it is rebound to the new function. Returns a function.

## `varglobal`

Function: `(varglobal name init)`

Dynamically create a global var.

## `walk`

Function: `(walk f form)`

Iterate over the values in ast and apply `f` to them. Collect the results in a data structure. If ast is not a table, struct, array, or tuple, returns form.

## `warn-compile`

Function: `(warn-compile msg level where &opt line col)`

Default handler for a compile warning.

## `when`

Macro: `(when condition & body)`

Evaluates the body when the condition is true. Otherwise returns nil.

## `when-let`

Macro: `(when-let bindings & body)`

Same as `(if-let bindings (do ;body))`.

## `when-with`

Macro: `(when-with [binding ctor dtor] & body)`

Similar to with, but if binding is false or nil, returns nil without evaluating the body. Otherwise, the same as `with`.

## `with`

Macro: `(with [binding ctor dtor] & body)`

Evaluate `body` with some resource, which will be automatically cleaned up if there is an error in `body`. `binding` is bound to the expression `ctor`, and `dtor` is a function or callable that is passed the binding. If no destructor (`dtor`) is given, will call :close on the resource.

## `with-dyns`

Macro: `(with-dyns bindings & body)`

Run a block of code in a new fiber that has some dynamic bindings set. The fiber will not mask errors or signals, but the dynamic bindings will be properly unset, as dynamic bindings are fiber-local.

## `with-env`

Macro: `(with-env env & body)`

Run a block of code with a given environment table

## `with-syms`

Macro: `(with-syms syms & body)`

Evaluates `body` with each symbol in `syms` bound to a generated, unique symbol.

## `with-vars`

Macro: `(with-vars vars & body)`

Evaluates `body` with each var in `vars` temporarily bound. Similar signature to `let`, but each binding must be a var.

## `xprin`

Function: `(xprin to & xs)`

Print to a file or other value explicitly (no dynamic bindings). The value to print to is the first argument, and is otherwise the same as `prin`. Returns nil.

## `xprinf`

Function: `(xprinf to fmt & xs)`

Like `prinf` but prints to an explicit file or value `to`. Returns nil.

## `xprint`

Function: `(xprint to & xs)`

Print to a file or other value explicitly (no dynamic bindings) with a trailing newline character. The value to print to is the first argument, and is otherwise the same as `print`. Returns nil.

## `xprintf`

Function: `(xprintf to fmt & xs)`

Like `printf` but prints to an explicit file or value `to`. Returns nil.

## `yield`

Function: `(yield &opt x)`

Yield a value to a parent fiber. When a fiber yields, its execution is paused until another thread resumes it. The fiber will then resume, and the last yield call will return the value that was passed to resume.

## `zero?`

Function: `(zero? x)`

Check if x is zero.

## `zipcoll`

Function: `(zipcoll ks vs)`

Creates a table from `ks` and `vs` by pairing values at the same index from each. If `ks` or `vs` has more values than the other, the extra values are ignored. Returns a new table.

`ks` and `vs` can by bytes, indexed, fibers, or abstract types with suitable `get` and `next` methods.

# The array module

## `array/clear`

Function: `(array/clear arr)`

Empties an array `arr`, setting its count to 0 but does not free the backing capacity. Returns `arr`.

## `array/concat`

Function: `(array/concat arr & parts)`

Concatenates `parts`, a variable number of arrays and tuples, into the first argument `arr` which must be an array. If any of `parts` are arrays or tuples, their values are inserted into `arr`. Otherwise, each value in `parts` will be appended to `arr` in order. Returns `arr`.

## `array/ensure`

Function: `(array/ensure arr capacity growth)`

Ensures that the memory backing the array `arr` is large enough for `capacity` items at the given rate `growth`. `capacity` and `growth` must be integers. If the backing capacity is already enough, then there is no change. Otherwise, the backing memory will be reallocated so that there is enough space. Returns `arr`.

## `array/fill`

Function: `(array/fill arr &opt val)`

Replace all values of an array `arr` with `val` (defaulting to nil) without changing the length of `arr`. Returns `arr`.

## `array/insert`

Function: `(array/insert arr at & xs)`

Insert all `xs` into array `arr` at index `at`. `at` can be an integer between 0 and the length of `arr`. If `at` is negative, will index backwards from the end of `arr`, inserting after the index such that inserting at -1 appends to `arr`. Returns `arr`.

## `array/join`

Function: `(array/join arr & parts)`

Join `parts`, a variable number of arrays and tuples, into the first argument `arr` which must be an array. Returns `arr`.

## `array/new`

Function: `(array/new capacity)`

Creates and returns a new empty array with a pre-allocated capacity. The same as `array` but can be more efficient if the maximum size is known.

## `array/new-filled`

Function: `(array/new-filled n &opt val)`

Creates and returns a new array of `n` values, all set to `val`, which defaults to nil.

## `array/peek`

Function: `(array/peek arr)`

Returns the last value of an array `arr`. Does not modify `arr`.

## `array/pop`

Function: `(array/pop arr)`

Remove and return the last value of an array `arr`. If `arr` is empty, returns nil. Modifies `arr`.

## `array/push`

Function: `(array/push arr & xs)`

Push all the values of `xs` to the end of an array `arr`. Returns `arr`.

## `array/remove`

Function: `(array/remove arr at &opt n)`

Remove up to `n` values starting at index `at` in array `arr`. `at` can index from the end of the array with a negative index, and `n` must be a non-negative integer. By default `n` is 1. Returns `arr`.

## `array/slice`

Function: `(array/slice ind &opt start end)`

Same as `tuple/slice`, but returns an array.

## `array/trim`

Function: `(array/trim arr)`

Set the backing capacity of an array `arr` to its current length. Returns `arr`.

## `array/weak`

Function: `(array/weak capacity)`

Creates and returns a new empty array with a pre-allocated capacity and support for weak references. Similar to `array/new`.

# The buffer module

## `buffer/bit`

Function: `(buffer/bit buf bit-index)`

Gets the bit at `bit-index` in a buffer, `buf`. Returns true if the bit is set, false if not.

## `buffer/bit-clear`

Function: `(buffer/bit-clear buf bit-index)`

Clears the bit at `bit-index` in a buffer, `buf`. Returns `buf`.

## `buffer/bit-set`

Function: `(buffer/bit-set buf bit-index)`

Sets the bit at `bit-index` in a buffer, `buf`. Returns `buf`.

## `buffer/bit-toggle`

Function: `(buffer/bit-toggle buf bit-index)`

Toggles the bit at `bit-index` in a buffer, `buf`. Returns `buf`.

## `buffer/blit`

Function: `(buffer/blit dest src &opt dest-start src-start src-end)`

Insert the contents of `src` into `dest`. Can optionally take indices that indicate which part of `src` to copy into which part of `dest`. Indices can be negative in order to index from the end of `src` or `dest`. Returns `dest`.

## `buffer/clear`

Function: `(buffer/clear buf)`

Sets the size of a buffer, `buf`, to 0 and empties it. `buf` retains its memory so it can be efficiently refilled. Returns `buf`.

## `buffer/fill`

Function: `(buffer/fill buf &opt byte)`

Fill up a buffer, `buf`, with bytes, defaulting to 0s. Does not change `buf`'s length. Returns `buf`.

## `buffer/format`

Function: `(buffer/format buf fmt & args)`

Formats `fmt`, similar to `sprintf()`, with `args` into a buffer `buf`. Returns buf.

## `buffer/format-at`

Function: `(buffer/format-at buf at fmt & args)`

Formats `fmt`, similar to `sprintf()`, with `args` into a buffer `buf`, starting at index `at`. Returns buf.

## `buffer/from-bytes`

Function: `(buffer/from-bytes & byte-vals)`

Creates a buffer from integer parameters with byte values. All integers will be coerced to the range of 1 byte 0-255.

## `buffer/new`

Function: `(buffer/new capacity)`

Creates a new, empty buffer with enough backing memory for `capacity` bytes. Returns a new buffer of length 0.

## `buffer/new-filled`

Function: `(buffer/new-filled n &opt byte)`

Creates a new buffer of length `n` filled up with `byte`. By default, `byte` is 0. Returns the new buffer.

## `buffer/popn`

Function: `(buffer/popn buf n)`

Removes the last `n` bytes from a buffer, `buf`. Returns `buf`.

## `buffer/push`

Function: `(buffer/push buf & xs)`

Push both single bytes and bytes type values to a buffer, `buf`. Values in `xs` that are bytes are pushed to `buf` as bytes, while bytes type values have their individual bytes pushed. Thus, this function behaves like both `buffer/push-byte` and `buffer/push-string`. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/push-at`

Function: `(buffer/push-at buf index & xs)`

Same as `buffer/push`, but copies the new data into `buf` at index `index`.

## `buffer/push-byte`

Function: `(buffer/push-byte buf & xs)`

Append bytes to a buffer, `buf`. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/push-float32`

Function: `(buffer/push-float32 buf order data)`

Push the underlying bytes of a 32 bit float, `data`, onto the end of the buffer, `buf`. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/push-float64`

Function: `(buffer/push-float64 buf order data)`

Push the underlying bytes of a 64 bit float, `data`, onto the end of the buffer, `buf`. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/push-string`

Function: `(buffer/push-string buf & xs)`

Push bytes type values onto the end of a buffer, `buf`. Each `xs` should be a bytes type. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/push-uint16`

Function: `(buffer/push-uint16 buf order data)`

Push a 16 bit unsigned integer, `data`, onto the end of a buffer, `buf`. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/push-uint32`

Function: `(buffer/push-uint32 buf order data)`

Push a 32 bit unsigned integer, `data` onto the end of a buffer, `buf`. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/push-uint64`

Function: `(buffer/push-uint64 buf order data)`

Push a 64 bit unsigned integer, `data`, onto the end of a buffer, `buf`. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/push-word`

Function: `(buffer/push-word buf & xs)`

Append machine words to a buffer, `buf`. The 4 bytes of the integer are appended in two's complement, little endian order, unsigned for all x. Returns `buf`. Expands `buf` as needed. Throws an error if size limit is exceeded.

## `buffer/slice`

Function: `(buffer/slice bytes &opt start end)`

Same as `string/slice`, but returns a buffer.

## `buffer/trim`

Function: `(buffer/trim buf)`

Set the backing capacity of a buffer, `buf`, to its current length. Returns `buf`.

# The bundle module

## `bundle/add`

Function: `(bundle/add manifest src &opt dest chmod-mode)`

Add a file or directory during an install relative to `(dyn *syspath*)`. Added files and directories will be recorded in the bundle manifest such that they are properly tracked and removed during an upgrade or uninstall.

## `bundle/add-bin`

Function: `(bundle/add-bin manifest src &opt filename chmod-mode)`

Add a file to the "bin" subdirectory of the current syspath. By default, files will be set to be executable.

## `bundle/add-directory`

Function: `(bundle/add-directory manifest dest &opt chmod-mode)`

Add a directory during an install relative to `(dyn *syspath*)`.

## `bundle/add-file`

Function: `(bundle/add-file manifest src &opt dest chmod-mode)`

Add a file during an install relative to `(dyn *syspath*)`.

## `bundle/add-manpage`

Function: `(bundle/add-manpage manifest src &opt mansec)`

Add a file to the man subdirectory of the current syspath. Files are copied inside a directory `mansec`. By default, `mansec` is "man1".

## `bundle/install`

Function: `(bundle/install path &keys config)`

Install a bundle from the local filesystem. The name of the bundle is the value mapped to :name in either `config` or the info file. There are 5 hooks called during installation (postdeps, clean, build, install and check). A user can register a hook by defining a function with the same name in the bundle script.

## `bundle/installed?`

Function: `(bundle/installed? bundle-name)`

Check if a bundle is installed.

## `bundle/list`

Function: `(bundle/list)`

Get a list of all installed bundles in lexical order.

## `bundle/manifest`

Function: `(bundle/manifest bundle-name)`

Get the manifest for a given installed bundle.

## `bundle/prune`

Function: `(bundle/prune)`

Remove all orphaned bundles from the current syspath. An orphaned bundle is a bundle that is marked for :auto-remove and is not depended on by any other bundle.

## `bundle/reinstall`

Function: `(bundle/reinstall bundle-name &keys new-config)`

Reinstall an existing bundle from the local source code.

## `bundle/replace`

Function: `(bundle/replace bundle-name path &keys new-config)`

Reinstall an existing bundle from a new directory. Similar to bundle/reinstall, but installs the replacement bundle from any directory. This is necessary to replace a package without breaking any dependencies.

## `bundle/topolist`

Function: `(bundle/topolist)`

Get topological order of all bundles, such that each bundle is listed after its dependencies.

## `bundle/uninstall`

Function: `(bundle/uninstall bundle-name)`

Remove a bundle from the current syspath. There is 1 hook called during uninstallation (uninstall). A user can register a hook by defining a function with the same name in the bundle script.

## `bundle/update-all`

Function: `(bundle/update-all &keys configs)`

Reinstall all bundles.

## `bundle/whois`

Function: `(bundle/whois path)`

Given a file path, figure out which bundle installed it.

# The debug module

## `debug/arg-stack`

Function: `(debug/arg-stack fib)`

Gets all values currently on a fiber `fib`'s argument stack. Normally this is empty unless `fib` signals while pushing arguments to make a function call. Returns a new array.

## `debug/break`

Function: `(debug/break source line col)`

Sets a breakpoint in `source` at a given line and column. Will throw an error if the breakpoint location cannot be found. For example

	(debug/break "core.janet" 10 4)

will set a breakpoint at line 10, 4th column of the file core.janet.

## `debug/fbreak`

Function: `(debug/fbreak fun &opt pc)`

Set a breakpoint in a given function. pc is an optional offset, which is in bytecode instructions. fun is a function value. Will throw an error if the offset is too large or negative.

## `debug/lineage`

Function: `(debug/lineage fib)`

Returns an array of all child fibers from a root fiber. This function is useful when a fiber signals or errors to an ancestor fiber. Using this function, the fiber handling the error can see which fiber raised the signal. This function should be used mostly for debugging purposes.

## `debug/stack`

Function: `(debug/stack fib)`

Gets information about the stack as an array of tables. Each table in the array contains information about a stack frame. The top-most, current stack frame is the first table in the array, and the bottom-most stack frame is the last value. Each stack frame contains some of the following attributes:

\* :c - true if the stack frame is a c function invocation

\* :source-column - the current source column of the stack frame

\* :function - the function that the stack frame represents

\* :source-line - the current source line of the stack frame

\* :name - the human-friendly name of the function

\* :pc - integer indicating the location of the program counter

\* :source - string with the file path or other identifier for the source code

\* :slots - array of all values in each slot

\* :tail - boolean indicating a tail call

## `debug/stacktrace`

Function: `(debug/stacktrace fib &opt err prefix)`

Prints a nice looking stack trace for a fiber `fib`. Optionally provide an error value `err` to print the stack trace with. If `prefix` is nil or not provided, skips the error line. Returns `fib`.

## `debug/step`

Function: `(debug/step fib &opt x)`

Run a fiber `fib` for one virtual instruction of the Janet machine. Optionally pass in a value `x` that will be passed as the resuming value. Returns the signal value, which is usually nil, as breakpoints raise nil signals.

## `debug/unbreak`

Function: `(debug/unbreak source line col)`

Remove a breakpoint from `source` at a given `line` and `col`. Will throw an error if the breakpoint cannot be found.

## `debug/unfbreak`

Function: `(debug/unfbreak fun &opt pc)`

Unset a breakpoint set with debug/fbreak.

# The ev module

## `ev/acquire-lock`

Function: `(ev/acquire-lock lock)`

Acquire a lock such that this operating system thread is the only thread with access to this resource. This will block this entire thread until the lock becomes available, and will not yield to other fibers on this system thread.

## `ev/acquire-rlock`

Function: `(ev/acquire-rlock rwlock)`

Acquire a read lock an a read-write lock.

## `ev/acquire-wlock`

Function: `(ev/acquire-wlock rwlock)`

Acquire a write lock on a read-write lock.

## `ev/all-tasks`

Function: `(ev/all-tasks)`

Get an array of all active task fibers that are being used by the scheduler.

## `ev/call`

Function: `(ev/call f & args)`

Call a function asynchronously. Returns a task fiber that is scheduled to run the function.

## `ev/cancel`

Function: `(ev/cancel fib err)`

Cancel a suspended task fiber `fib` in the event loop. Differs from `cancel` in that it returns the canceled fiber immediately.

## `ev/capacity`

Function: `(ev/capacity chan)`

Get number of items a channel `chan` can store before blocking writers.

## `ev/chan`

Function: `(ev/chan &opt capacity)`

Create a new channel. capacity is the number of values to queue before blocking writers, defaults to 0 if not provided. Returns a new channel.

## `ev/chan-close`

Function: `(ev/chan-close chan)`

Close a channel `chan`. Once closed, causes all pending reads and writes to return nil. Returns `chan`.

## `ev/chunk`

Function: `(ev/chunk stream n &opt buf timeout)`

Same as `ev/read`, but does not return early if less than `n` bytes are available. If an end-of-stream is reached, returns early with the collected bytes.

## `ev/close`

Function: `(ev/close stream)`

Close a stream. This should be the same as calling (:close stream) for all streams.

## `ev/count`

Function: `(ev/count chan)`

Get number of items waiting in a channel `chan`.

## `ev/deadline`

Function: `(ev/deadline sec &opt tocancel tocheck intr?)`

Schedules the event loop to try to cancel the `tocancel` task as with `ev/cancel`. After `sec` seconds, the event loop will attempt cancellation of `tocancel` if the `tocheck` fiber is resumable. `sec` is a number that can have a fractional part. `tocancel` defaults to `(fiber/root)`, but if specified, must be a task (root fiber). `tocheck` defaults to `(fiber/current)`, but if specified, must be a fiber. Returns `tocancel` immediately. If `interrupt?` is set to true, will create a background thread to try to interrupt the VM if the timeout expires.

## `ev/do-thread`

Macro: `(ev/do-thread & body)`

Run some code in a new thread. Suspends the current fiber until the thread is complete, and evaluates to nil.

## `ev/full`

Function: `(ev/full chan)`

Returns true if a channel `chan` is full, false otherwise.

## `ev/gather`

Macro: `(ev/gather & bodies)`

Create and run a number of fibers in parallel (created from `bodies`) and resume the current fiber after they complete. Shorthand for `ev/go-gather`. Returns the gathered results in an array.

## `ev/give`

Function: `(ev/give chan val)`

Write `val` to a channel `chan`, suspending the current fiber if `chan` is full. Returns `chan` on success, nil otherwise.

## `ev/give-supervisor`

Function: `(ev/give-supervisor tag & payload)`

Send a message to the current supervisor channel if there is one. The message will be a tuple of all of the arguments combined into a single message, where the first element is tag. By convention, tag should be a keyword indicating the type of message. Returns nil.

## `ev/go`

Function: `(ev/go fiber-or-fun &opt value supervisor)`

Put a fiber on the event loop to be resumed later. If a function is used, it is wrapped with `fiber/new` first. Returns a task fiber. Optionally pass a value to resume with, otherwise resumes with nil. An optional `core/channel` can be provided as a supervisor. When various events occur in the newly scheduled fiber, an event will be pushed to the supervisor. If not provided, the new fiber will inherit the current supervisor.

## `ev/go-gather`

Function: `(ev/go-gather thunks)`

Run a dyanmic number of fibers in parallel and resume the current fiber after they complete. Takes an array of functions or fibers, `thunks`, that will be run via `ev/go` in another task. Returns the gathered results in an array.

## `ev/lock`

Function: `(ev/lock)`

Create a new lock to coordinate threads.

## `ev/read`

Function: `(ev/read stream n &opt buf timeout)`

Read at most `n` bytes into a buffer asynchronously from a stream. `n` can also be `:all` to read into the buffer until end of stream. Optionally provide a buffer, `buf`, to write into and `timeout` in seconds after which to cancel the operation and raise an error. Returns the buffer if the read was successful or nil if end-of-stream reached. Raises an error if there were problems with the IO operation.

## `ev/release-lock`

Function: `(ev/release-lock lock)`

Release a lock such that other threads may acquire it.

## `ev/release-rlock`

Function: `(ev/release-rlock rwlock)`

Release a read lock on a read-write lock

## `ev/release-wlock`

Function: `(ev/release-wlock rwlock)`

Release a write lock on a read-write lock

## `ev/rselect`

Function: `(ev/rselect & clauses)`

Similar to ev/select, but will try clauses in a random order for fairness.

## `ev/rwlock`

Function: `(ev/rwlock)`

Create a new read-write lock to coordinate threads.

## `ev/select`

Function: `(ev/select & clauses)`

Block until the first of several channel operations occur. Returns a tuple of the form \[:give chan], \[:take chan x], or \[:close chan], where a :give tuple is the result of a write and a :take tuple is the result of a read. Each clause must be either a channel (for a channel take operation) or a tuple \[channel x] (for a channel give operation). Operations are tried in order such that earlier clauses take precedence over later clauses. Both give and take operations can return a \[:close chan] tuple, which indicates that the specified channel was closed while waiting, or that the channel was already closed.

## `ev/sleep`

Function: `(ev/sleep sec)`

Suspend the current fiber for sec seconds without blocking the event loop.

## `ev/spawn`

Macro: `(ev/spawn & body)`

Run some code in a new task fiber. This is shorthand for `(ev/go (fn [] ;body))`.

## `ev/spawn-thread`

Macro: `(ev/spawn-thread & body)`

Run some code in a new thread. Like `ev/do-thread`, but returns nil immediately.

## `ev/take`

Function: `(ev/take chan)`

Read from a channel `chan`, suspending the current fiber if no value is available.

## `ev/thread`

Function: `(ev/thread main &opt value flags supervisor)`

Run `main` in a new operating system thread, optionally passing `value` to resume with. The parameter `main` can either be a fiber, or a function that accepts 0 or 1 arguments. Unlike `ev/go`, this function will suspend the current fiber until the thread is complete. If you want to run the thread without waiting for a result, pass the `:n` flag to return nil immediately. Otherwise, returns nil. Available flags:

\* `:n` - return immediately \* `:t` - set the task-id of the new thread to value. The task-id is passed in messages to the supervisor channel. \* `:a` - don't copy abstract registry to new thread (performance optimization) \* `:c` - don't copy cfunction registry to new thread (performance optimization)

## `ev/thread-chan`

Function: `(ev/thread-chan &opt limit)`

Create a threaded channel. A threaded channel is a channel that can be shared between threads and used to communicate between any number of operating system threads.

## `ev/to-file`

Function: `(ev/to-file)`

Create core/file copy of the stream. This value can be used when blocking IO behavior is needed.

## `ev/with-deadline`

Macro: `(ev/with-deadline sec & body)`

Create a fiber to execute `body`, schedule the event loop to cancel the task (root fiber) associated with `body`'s fiber, and start `body`'s fiber by resuming it.

The event loop will try to cancel the root fiber if `body`'s fiber has not completed after at least `sec` seconds.

`sec` is a number that can have a fractional part.

## `ev/with-lock`

Macro: `(ev/with-lock lock & body)`

Run a body of code after acquiring a lock. Will automatically release the lock when done.

## `ev/with-rlock`

Macro: `(ev/with-rlock lock & body)`

Run a body of code after acquiring read access to an rwlock. Will automatically release the lock when done.

## `ev/with-wlock`

Macro: `(ev/with-wlock lock & body)`

Run a body of code after acquiring write access to an rwlock. Will automatically release the lock when done.

## `ev/write`

Function: `(ev/write stream data &opt timeout)`

Write data to a stream, suspending the current fiber until the write completes. Takes an optional timeout in seconds, after which will return nil. Returns nil, or raises an error if the write failed.

# The ffi module

## `ffi/align`

Function: `(ffi/align ffi-type)`

Get the align of an FFI type `ffi-type` in bytes.

## `ffi/call`

Function: `(ffi/call ptr signature & args)`

Call a raw pointer `ptr` as a function pointer. The function signature specifies how Janet values in `args` are converted to native machine types.

## `ffi/calling-conventions`

Function: `(ffi/calling-conventions)`

Get an array of all supported calling conventions on the current architecture. Some architectures may have some FFI functionality (`ffi/malloc`, `ffi/free`, `ffi/read`, `ffi/write`, etc.) but not support any calling conventions. This function can be used to get all supported calling conventions that can be used on this architecture. All architectures support the `:none` calling convention which is a placeholder that cannot be used at runtime.

## `ffi/close`

Function: `(ffi/close ffi-native)`

Free a native object `ffi-native`. Dereferencing pointers to symbols in the object has undefined behavior after freeing.

## `ffi/context`

Function: `(ffi/context &opt native-path &named map-symbols lazy)`

Set the path of the dynamic library to implicitly bind, as well as other global state for ease of creating native bindings.

## `ffi/defbind`

Macro: `(ffi/defbind name ret-type & body)`

Generate bindings for native functions in a convenient manner.

## `ffi/defbind-alias`

Macro: `(ffi/defbind-alias name alias ret-type & body)`

Generate bindings for native functions in a convenient manner. Similar to `ffi/defbind` but allows for the janet function name to be different than the FFI function.

## `ffi/free`

Function: `(ffi/free ptr)`

Free memory reachable from `ptr` allocated with `ffi/malloc`. Returns nil.

## `ffi/jitfn`

Function: `(ffi/jitfn bytes)`

Create an abstract type that can be used as the pointer argument to `ffi/call`. The content of `bytes` is architecture specific machine code that will be copied into executable memory.

## `ffi/lookup`

Function: `(ffi/lookup ffi-native sym-name)`

Lookup a symbol `sym-name` from a native object `ffi-native`. All symbol lookups return a raw pointer if the symbol is found, else nil.

## `ffi/malloc`

Function: `(ffi/malloc size)`

Allocates memory directly using the janet memory allocator. Memory allocated in this way must be freed manually! Returns a raw pointer, or nil if size = 0.

## `ffi/native`

Function: `(ffi/native &opt path)`

Load a shared object or dll from the given path, and do not extract or run any code from it. This is different than `native`, which will run initialization code to get a module table. If `path` is nil, opens the current running binary. Returns a `core/native`.

## `ffi/pointer-buffer`

Function: `(ffi/pointer-buffer ptr capacity &opt n offset)`

Create a buffer from a pointer `ptr`. The underlying memory of the buffer will not be reallocated or freed by the garbage collector, allowing unmanaged, mutable memory to be manipulated with buffer functions. Attempts to resize or extend the buffer beyond its initial capacity will raise an error. As with many FFI functions, this is memory unsafe and can potentially allow out of bounds memory access. Returns a new buffer.

## `ffi/pointer-cfunction`

Function: `(ffi/pointer-cfunction ptr &opt name source line)`

Create a C Function from a raw pointer `ptr`. Optionally give the cfunction a name and source location for stack traces and debugging.

## `ffi/read`

Function: `(ffi/read ffi-type bytes &opt offset)`

Parse a native struct out of a buffer and convert it to normal Janet data structures. This function is the inverse of `ffi/write`. `bytes` can also be a raw pointer, although this is unsafe.

## `ffi/signature`

Function: `(ffi/signature calling-convention ret-type & arg-types)`

Create a function signature object that can be used to make calls with raw function pointers.

## `ffi/size`

Function: `(ffi/size ffi-type)`

Get the size of an FFI type `ffi-type` in bytes.

## `ffi/struct`

Function: `(ffi/struct & ffi-types)`

Create a struct type definition from `ffi-types` that can be used to pass structs into native functions.

## `ffi/trampoline`

Function: `(ffi/trampoline cc)`

Get a native function pointer that can be used as a callback and passed to C libraries. This callback trampoline has the signature `void trampoline(void *ctx, void *userdata)` in the given calling convention. This is the only function signature supported. It is up to the programmer to ensure that the `userdata` argument contains a janet function that will be called with one argument, `ctx` which is an opaque pointer. This pointer can be further inspected with `ffi/read`.

## `ffi/write`

Function: `(ffi/write ffi-type data &opt buf index)`

Append a native type, `ffi-type`, to a buffer as it would appear in memory. This can be used to pass pointers to structs in the ffi, or send C/C++/native structs over the network or to files. Returns a modified buffer, `buf`, or a new buffer if not supplied.

# The fiber module

## `fiber/can-resume?`

Function: `(fiber/can-resume? fib)`

Check if a fiber `fib` is finished and cannot be resumed.

## `fiber/current`

Function: `(fiber/current)`

Returns the currently running fiber.

## `fiber/getenv`

Function: `(fiber/getenv fib)`

Gets the environment for a fiber `fib`. Returns nil if no such table is set yet.

## `fiber/last-value`

Function: `(fiber/last-value fib)`

Get the last value returned or signaled from a fiber `fib`.

## `fiber/maxstack`

Function: `(fiber/maxstack fib)`

Gets the maximum stack size in janet values allowed for a fiber. While memory for the fiber's stack is not allocated up front, the fiber will not allocated more than this amount and will throw a stack-overflow error if more memory is needed.

## `fiber/new`

Function: `(fiber/new func &opt sigmask env)`

Create a new fiber with function body func. Can optionally take a set of signals `sigmask` to capture from child fibers, and an environment table `env`. The mask is specified as a keyword where each character is used to indicate a signal to block. If the ev module is enabled, and this fiber is used as an argument to `ev/go`, these "blocked" signals will result in messages being sent to the supervisor channel. The default sigmask is :y. For example,

(fiber/new myfun :e123)

blocks error signals and user signals 1, 2 and 3. The signals are as follows:

\* :a - block all signals \* :d - block debug signals \* :e - block error signals \* :t - block termination signals: error + user\[0-4] \* :u - block user signals \* :y - block yield signals \* :w - block await signals (user9) \* :r - block interrupt signals (user8) \* :0-9 - block a specific user signal

The sigmask argument also can take environment flags. If any mutually exclusive flags are present, the last flag takes precedence.

\* :i - inherit the environment from the current fiber \* :p - the environment table's prototype is the current environment table

## `fiber/root`

Function: `(fiber/root)`

Returns the current root fiber. The root fiber is the oldest ancestor that does not have a parent. Note that a root fiber is also a task fiber.

## `fiber/setenv`

Function: `(fiber/setenv fib tab)`

Sets the environment table for a fiber `fib` to `tab`. Set to nil to remove the current environment.

## `fiber/setmaxstack`

Function: `(fiber/setmaxstack fib maxstack)`

Sets the maximum stack size in janet values for a fiber. By default, the maximum stack size is usually 8192.

## `fiber/status`

Function: `(fiber/status fib)`

Get the status of a fiber. The status will be one of:

\* :dead - the fiber has finished \* :error - the fiber has errored out \* :debug - the fiber is suspended in debug mode \* :pending - the fiber has been yielded \* :user(0-7) - the fiber is suspended by a user signal \* :interrupted - the fiber was interrupted \* :suspended - the fiber is waiting to be resumed by the scheduler \* :new - the fiber has just been created and not yet run \* :alive - the fiber is currently running and cannot be resumed

# The file module

## `file/close`

Function: `(file/close f)`

Close a file and release all related resources. When you are done reading a file, close it to prevent a resource leak and let other processes read the file.

## `file/flush`

Function: `(file/flush f)`

Flush any buffered bytes to the file system. In most files, writes are buffered for efficiency reasons. Returns the file handle.

## `file/lines`

Function: `(file/lines file)`

Return an iterator over the lines of a file.

## `file/open`

Function: `(file/open path &opt mode buffer-size)`

Open a file. `path` is an absolute or relative path, and `mode` is a set of flags indicating the mode to open the file in. `mode` is a keyword where each character represents a flag. If the file cannot be opened, returns nil, otherwise returns the new file handle. Mode flags:

\* `r` - allow reading from file \* `w` - allow writing to file \* `a` - append to file

After one of the initial flags, 0 or more of the following flags can be appended:

\* `b` - open file in binary mode (rather than text mode) \* `+` - open file for both reading and writing \* `n` - error if file cannot be opened instead of returning nil

See `fopen()` (`<stdio.h>`, C99) for further details.

## `file/read`

Function: `(file/read f what &opt buf)`

Read a number of bytes from a file `f` into a buffer. A buffer `buf` can be provided as an optional third argument, otherwise a new buffer is created. `what` can either be an integer or a keyword. Returns the buffer with file contents. Values for `what`:

\* :all - read the whole file

\* :line - read up to and including the next newline character

\* n (integer) - read up to n bytes from the file

## `file/seek`

Function: `(file/seek f whence &opt n)`

Jump to a relative location in the file `f`. `whence` must be one of:

\* :cur - jump relative to the current file location

\* :set - jump relative to the beginning of the file

\* :end - jump relative to the end of the file

By default, `n` is 0. Optionally a value `n` may be passed for the relative number of bytes to seek in the file. `n` may be a real number to handle large files of more than 4GB. Returns the file handle.

## `file/tell`

Function: `(file/tell f)`

Get the current value of the file position for file `f`.

## `file/temp`

Function: `(file/temp)`

Open an anonymous temporary file that is removed on close. Raises an error on failure.

## `file/write`

Function: `(file/write f & bytes)`

Writes to a file `f`. Each value of `bytes` must be a string, buffer, symbol, or keyword. Returns the file.

# The filewatch module

## `filewatch/add`

Function: `(filewatch/add watcher path flags & more-flags)`

Add a path to the watcher. Available flags and event types depend on the current OS, and are as follows.

Flags

Windows/MINGW (correspond to `FILE_NOTIFY_CHANGE_*` flags in win32 documentation):

\* `:all` - trigger an event for all of the below triggers. \* `:attributes` - `FILE_NOTIFY_CHANGE_ATTRIBUTES` \* `:creation` - `FILE_NOTIFY_CHANGE_CREATION` \* `:dir-name` - `FILE_NOTIFY_CHANGE_DIR_NAME` \* `:last-access` - `FILE_NOTIFY_CHANGE_LAST_ACCESS` \* `:last-write` - `FILE_NOTIFY_CHANGE_LAST_WRITE` \* `:security` - `FILE_NOTIFY_CHANGE_SECURITY` \* `:size` - `FILE_NOTIFY_CHANGE_SIZE` \* `:recursive` - watch subdirectories recursively

Linux (correspond to `IN_*` flags from `<sys/inotify.h>`):

\* `:access` - `IN_ACCESS` \* `:all` - `IN_ALL_EVENTS` \* `:attrib` - `IN_ATTRIB` \* `:close-nowrite` - `IN_CLOSE_NOWRITE` \* `:close-write` - `IN_CLOSE_WRITE` \* `:create` - `IN_CREATE` \* `:delete` - `IN_DELETE` \* `:delete-self` - `IN_DELETE_SELF` \* `:ignored` - `IN_IGNORED` \* `:modify` - `IN_MODIFY` \* `:move-self` - `IN_MOVE_SELF` \* `:moved-from` - `IN_MOVED_FROM` \* `:moved-to` - `IN_MOVED_TO` \* `:open` - `IN_OPEN` \* `:q-overflow` - `IN_Q_OVERFLOW` \* `:unmount` - `IN_UNMOUNT`

BSDs and macos (correspond to `NOTE_*` flags from `<sys/event.h>`). Not all flags are available on all systems:

\* `:all` - All available `NOTE_*` flags on the current platform \* `:attrib` - `NOTE_ATTRIB` \* `:close-write` - `NOTE_CLOSE_WRITE` \* `:close` - `NOTE_CLOSE` \* `:delete` - `NOTE_DELETE` \* `:extend` - `NOTE_EXTEND` \* `:funlock` - `NOTE_FUNLOCK` \* `:link` - `NOTE_LINK` \* `:open` - `NOTE_OPEN` \* `:read` - `NOTE_READ` \* `:rename` - `NOTE_RENAME` \* `:revoke` - `NOTE_REVOKE` \* `:truncate` - `NOTE_TRUNCATE` \* `:write` - `NOTE_WRITE`

Event Types

On Windows, events will have the following possible types:

\* `:unknown` \* `:added` \* `:removed` \* `:modified` \* `:renamed-old` \* `:renamed-new`

On Linux and BSDs, events will have a `:type` corresponding to the possible flags, excluding `:all`.

## `filewatch/listen`

Function: `(filewatch/listen watcher)`

Listen for changes in the watcher.

## `filewatch/new`

Function: `(filewatch/new chan & default-flags)`

Create a new filewatcher that will give events to a channel `chan`. See `filewatch/add` for available flags.

When an event is triggered by the filewatcher, a struct containing information will be given to `chan` as with `ev/give`. The contents of `chan` depend on the OS, but will contain some common keys:

\* `:type` - type of the event that was raised \* `:file-name` - base file name of file that triggered the event \* `:dir-name` - directory name of file that triggered the event

Events will also contain keys specific to the host OS.

Windows has no extra properties on events.

Linux and BSDs have the following extra properties on events:

\* `:wd` - integer key returned by `filewatch/add` for path that triggered this. This is a file descriptor integer on BSD and macos.

\* `:wd-path` - string path for watched directory of file. For files, same as `:file-name`, and for directories, same as `:dir-name`.

\* `:cookie` - a semi-randomized integer used to associate related events, such as `:moved-from` and `:moved-to`.

## `filewatch/remove`

Function: `(filewatch/remove watcher path)`

Remove a path from the watcher.

## `filewatch/unlisten`

Function: `(filewatch/unlisten watcher)`

Stop listening for changes on a given watcher.

# The int module

## `int/s64`

Function: `(int/s64 value)`

Create a boxed signed 64 bit integer from a string value or a number.

## `int/to-bytes`

Function: `(int/to-bytes val &opt endianness buf)`

Write the bytes of an `int/s64` or `int/u64`, `val`, into a buffer. The optional `buf` parameter is an existing buffer to write to; if not provided, a new buffer will be created. Returns the modified buffer.

The `endianness` parameter indicates the byte order:

- `:be` - big-endian, most significant byte first - `:le` - little-endian, least significant byte first - `nil` or unset - system byte order

## `int/to-number`

Function: `(int/to-number value)`

Convert an int/u64 or int/s64 to a number. Fails if the number is out of range for an int64.

## `int/u64`

Function: `(int/u64 value)`

Create a boxed unsigned 64 bit integer from a string value or a number.

# The janet module

## `janet/build`

String.

The build identifier of the running janet program.

## `janet/config-bits`

Number.

The flag set of config options from `janetconf.h` which is used to check if native modules are compatible with the host program.

## `janet/version`

String.

The version number of the running janet program.

# The keyword module

## `keyword/slice`

Function: `(keyword/slice bytes &opt start end)`

Same as `string/slice`, but returns a keyword.

# The math module

## `math/-inf`

Number.

The number representing negative infinity

## `math/abs`

Function: `(math/abs x)`

Return the absolute value of x.

## `math/acos`

Function: `(math/acos x)`

Returns the arccosine of x.

## `math/acosh`

Function: `(math/acosh x)`

Returns the hyperbolic arccosine of x.

## `math/asin`

Function: `(math/asin x)`

Returns the arcsin of x.

## `math/asinh`

Function: `(math/asinh x)`

Returns the hyperbolic arcsine of x.

## `math/atan`

Function: `(math/atan x)`

Returns the arctangent of x.

## `math/atan2`

Function: `(math/atan2 y x)`

Returns the arctangent of y/x. Works even when x is 0.

## `math/atanh`

Function: `(math/atanh x)`

Returns the hyperbolic arctangent of x.

## `math/cbrt`

Function: `(math/cbrt x)`

Returns the cube root of x.

## `math/ceil`

Function: `(math/ceil x)`

Returns the smallest integer value number that is not less than x.

## `math/cos`

Function: `(math/cos x)`

Returns the cosine of x.

## `math/cosh`

Function: `(math/cosh x)`

Returns the hyperbolic cosine of x.

## `math/e`

Number.

The base of the natural log.

## `math/erf`

Function: `(math/erf x)`

Returns the error function of x.

## `math/erfc`

Function: `(math/erfc x)`

Returns the complementary error function of x.

## `math/exp`

Function: `(math/exp x)`

Returns e to the power of x.

## `math/exp2`

Function: `(math/exp2 x)`

Returns 2 to the power of x.

## `math/expm1`

Function: `(math/expm1 x)`

Returns e to the power of x minus 1.

## `math/floor`

Function: `(math/floor x)`

Returns the largest integer value number that is not greater than x.

## `math/frexp`

Function: `(math/frexp x)`

Returns a tuple of `[mantissa exponent]` from a number `x`.

## `math/gamma`

Function: `(math/gamma x)`

Returns gamma(x).

## `math/gcd`

Function: `(math/gcd x y)`

Returns the greatest common divisor between x and y.

## `math/hypot`

Function: `(math/hypot a b)`

Returns c from the equation c^2 = a^2 + b^2.

## `math/inf`

Number.

The number representing positive infinity

## `math/int-max`

Number.

The maximum contiguous integer representable by a double (2^53)

## `math/int-min`

Number.

The minimum contiguous integer representable by a double (-(2^53))

## `math/int32-max`

Number.

The maximum contiguous integer representable by a 32 bit signed integer

## `math/int32-min`

Number.

The minimum contiguous integer representable by a 32 bit signed integer

## `math/lcm`

Function: `(math/lcm x y)`

Returns the least common multiple of x and y.

## `math/ldexp`

Function: `(math/ldexp m e)`

Creates a new number from a mantissa and an exponent.

## `math/log`

Function: `(math/log x)`

Returns the natural logarithm of x.

## `math/log-gamma`

Function: `(math/log-gamma x)`

Returns log-gamma(x).

## `math/log10`

Function: `(math/log10 x)`

Returns the log base 10 of x.

## `math/log1p`

Function: `(math/log1p x)`

Returns (log base e of x) + 1 more accurately than (+ (math/log x) 1)

## `math/log2`

Function: `(math/log2 x)`

Returns the log base 2 of x.

## `math/nan`

Number.

Not a number (IEEE-754 NaN)

## `math/next`

Function: `(math/next x y)`

Returns the next representable floating point value after x in the direction of y.

## `math/pi`

Number.

The value pi.

## `math/pow`

Function: `(math/pow a x)`

Returns a to the power of x.

## `math/random`

Function: `(math/random)`

Returns a uniformly distributed random number between 0 and 1.

## `math/rng`

Function: `(math/rng &opt seed)`

Creates a Pseudo-Random number generator, with an optional seed. The seed should be an unsigned 32 bit integer or a buffer. Do not use this for cryptography. Returns a core/rng abstract type.

## `math/rng-buffer`

Function: `(math/rng-buffer rng n &opt buf)`

Get n random bytes and put them in a buffer. Creates a new buffer if no buffer is provided, otherwise appends to the given buffer. Returns the buffer.

## `math/rng-int`

Function: `(math/rng-int rng &opt lim)`

Get a random integer in the range \[0, `lim`) for a positive integer `lim` using the RNG `rng`. If `lim` not given, the default is 2^31 - 1.

## `math/rng-uniform`

Function: `(math/rng-uniform rng)`

Extract a random number in the range \[0, 1) from the RNG.

## `math/round`

Function: `(math/round x)`

Returns the integer nearest to x.

## `math/seedrandom`

Function: `(math/seedrandom seed)`

Set the seed for the random number generator. `seed` should be an integer or a buffer.

## `math/sin`

Function: `(math/sin x)`

Returns the sine of x.

## `math/sinh`

Function: `(math/sinh x)`

Returns the hyperbolic sine of x.

## `math/sqrt`

Function: `(math/sqrt x)`

Returns the square root of x.

## `math/tan`

Function: `(math/tan x)`

Returns the tangent of x.

## `math/tanh`

Function: `(math/tanh x)`

Returns the hyperbolic tangent of x.

## `math/trunc`

Function: `(math/trunc x)`

Returns the integer between x and 0 nearest to x.

# The module module

## `module/add-file-extension`

Function: `(module/add-file-extension ext loader)`

Add paths to `module/paths` for a given file extension such that the programmer can import a module by relative or absolute path from the current working directory. Returns the modified `module/paths`.

## `module/add-paths`

Function: `(module/add-paths ext loader)`

Add paths to `module/paths` for a given loader such that the generated paths behave like other module types, including relative imports and syspath imports. `ext` is the file extension to associate with this module type, including the dot. `loader` is the keyword name of a loader in `module/loaders`. Returns the modified `module/paths`.

## `module/add-syspath`

Function: `(module/add-syspath path)`

Add a custom syspath to `module/paths` by duplicating all entries that being with `:sys:` and adding duplicates with a specific path prefix instead.

## `module/cache`

Table.

A table, mapping loaded module identifiers to their environments.

## `module/expand-path`

Function: `(module/expand-path path template)`

Expands a path template as found in `module/paths` for `module/find`. This takes in a path (the argument to require) and a template string, to expand the path to a path that can be used for importing files. The replacements are as follows:

\* :all: -- the value of path verbatim.

\* :@all: -- Same as :all:, but if `path` starts with the @ character, the first path segment is replaced with a dynamic binding `(dyn <first path segment as keyword>)`.

\* :cur: -- the directory portion, if any, of (dyn :current-file)

\* :dir: -- the directory portion, if any, of the path argument

\* :name: -- the name component of path, with extension if given

\* :native: -- the extension used to load natives, .so or .dll

\* :sys: -- the system path, or (dyn :syspath)

## `module/find`

Function: `(module/find path &opt find-all)`

Try to match a module or path name from the patterns in `module/paths`. Returns a tuple `[fullpath kind]` where the kind is one of `:source`, `:native`, or `:image` if the module is found, otherwise a tuple with nil followed by an error message.

## `module/loaders`

Table.

A table of loading method names to loading functions. This table lets `require` and `import` load many different kinds of files as modules.

## `module/loading`

Table.

A table, mapping currently loading modules to true. Used to prevent circular dependencies.

## `module/paths`

Array.

The list of paths to look for modules, templated for `module/expand-path`. Each element is a two-element tuple, containing the path template and a keyword :source, :native, or :image indicating how `require` should load files found at these paths.

A tuple can also contain a third element, specifying a filter that prevents `module/find` from searching that path template if the filter doesn't match the input path. The filter can be a string or a predicate function, and is often a file extension, including the period.

## `module/value`

Function: `(module/value module sym &opt private)`

Given a module table, get the value bound to a symbol `sym`. If `private` is truthy, will also resolve private module symbols. If no binding is found, will return nil.

# The net module

## `net/accept`

Function: `(net/accept stream &opt timeout)`

Get the next connection on a server stream. This would usually be called in a loop in a dedicated fiber. Takes an optional timeout in seconds, after which will raise an error. Returns a new duplex stream which represents a connection to the client.

## `net/accept-loop`

Function: `(net/accept-loop stream handler)`

Shorthand for running a server stream that will continuously accept new connections. Blocks the current fiber until the stream is closed, and will return the stream.

## `net/address`

Function: `(net/address host port &opt cntype multi)`

Look up the connection information for a given `host`, `port`, and connection type `cntype`. Returns a handle that can be used to send datagrams over the network without establishing a connection. On POSIX platforms, you can use `:unix` for `host` to connect to a unix domain socket, where the name is given in the `port` argument. On Linux, abstract unix domain sockets are specified with a leading '@' character in `port`. If `multi` is truthy, returns all addresses that match in an array instead of just the first.

## `net/address-unpack`

Function: `(net/address-unpack address)`

Given an address returned by net/address, return a host, port pair. Unix domain sockets will have only the path in the returned tuple.

## `net/chunk`

Function: `(net/chunk stream nbytes &opt buf timeout)`

Same a net/read, but will wait for all n bytes to arrive rather than return early. Takes an optional timeout in seconds, after which will raise an error.

## `net/close`

Function: `(net/close stream)`

Alias for `ev/close`.

## `net/connect`

Function: `(net/connect host port &opt cntype bindhost bindport)`

Open a connection to communicate with a server at `host` `port`. Returns a duplex stream that can be used to communicate with the server. `cntype` is an optional keyword to specify a connection type, either `:stream` or `:datagram`; the default is `:stream`. `bindhost` and `bindport` are optional strings to select from what address to make the outgoing connection; the default is the same as using the OS's preferred address.

## `net/flush`

Function: `(net/flush stream)`

Make sure that a stream is not buffering any data. This temporarily disables Nagle's algorithm. Use this to make sure data is sent without delay. Returns stream.

## `net/listen`

Function: `(net/listen host port &opt cntype no-reuse)`

Creates a server. Returns a new stream that is neither readable nor writeable. Use `net/accept` or `net/accept-loop` to handle connections and start the server. The `cntype` parameter specifies the connection type, either `:stream` (usually TCP), or `:datagram` (usually UDP). If not specified, the default is `:stream`. The `host` and `port` arguments are the same as in `net/address`. The last boolean parameter `no-reuse` disables the use of `SO_REUSEADDR` and `SO_REUSEPORT` when creating a server on some operating systems.

## `net/localname`

Function: `(net/localname stream)`

Gets the local address and port in a tuple in that order.

## `net/peername`

Function: `(net/peername stream)`

Gets the remote peer's address and port in a tuple in that order.

## `net/read`

Function: `(net/read stream nbytes &opt buf timeout)`

Read up to n bytes from a stream, suspending the current fiber until the bytes are available. `n` can also be the keyword `:all` to read into the buffer until end of stream. If less than n bytes are available (and more than 0), will push those bytes and return early. Takes an optional timeout in seconds, after which will raise an error. Returns a buffer with up to n more bytes in it, or raises an error if the read failed.

## `net/recv-from`

Function: `(net/recv-from stream nbytes buf &opt timeout)`

Receives data from a server stream and puts it into a buffer. Returns the socket-address the packet came from. Takes an optional timeout in seconds, after which will raise an error.

## `net/send-to`

Function: `(net/send-to stream dest data &opt timeout)`

Writes a datagram to a server stream. dest is a the destination address of the packet. Takes an optional timeout in seconds, after which will raise an error. Returns stream.

## `net/server`

Function: `(net/server host port &opt handler cntype no-reuse)`

Starts a server with `net/listen`. Runs `net/accept-loop` asynchronously if `handler` is set and `cntype` is `:stream` (the default). It is invalid to set `handler` if `cntype` is `:datagram`. Returns the new server stream.

## `net/setsockopt`

Function: `(net/setsockopt stream option val)`

Set socket options. Supported options and associated value types are:

\* `:so-broadcast` - boolean \* `:so-reuseaddr` - boolean \* `:so-keepalive` - boolean \* `:ip-multicast-ttl` - number \* `:ip-add-membership` - string \* `:ip-drop-membership` - string \* `:ipv6-join-group` - string \* `:ipv6-leave-group` - string \* `:ipv6-multicast-hops` - number \* `:ipv6-unicast-hops` - number

## `net/shutdown`

Function: `(net/shutdown stream &opt mode)`

Stop communication on this socket in a graceful manner, either in both directions or just reading/writing from the stream. The `mode` parameter controls which communication to stop on the socket.

\* `:wr` is the default and prevents both reading new data from the socket and writing new data to the socket. \* `:r` disables reading new data from the socket. \* `:w` disable writing data to the socket.

Returns the original socket.

## `net/socket`

Function: `(net/socket &opt cntype address-family)`

Creates a new unbound socket. `cntype` is an optional keyword, either `:stream` (usually TCP), or `:datagram` (usually UDP). The default is `:stream`. `address-family` should be `:ipv4` or `:ipv6`.

## `net/write`

Function: `(net/write stream data &opt timeout)`

Write data to a stream, suspending the current fiber until the write completes. Takes an optional timeout in seconds, after which will raise an error. Returns nil, or raises an error if the write failed.

# The os module

## `os/arch`

Function: `(os/arch)`

Check the ISA that janet was compiled for. Returns one of:

\* :x86

\* :x64

\* :arm

\* :aarch64

\* :riscv32

\* :riscv64

\* :sparc

\* :wasm

\* :s390

\* :s390x

\* :unknown

## `os/cd`

Function: `(os/cd path)`

Change current directory to path. Returns nil on success, errors on failure.

## `os/chmod`

Function: `(os/chmod path mode)`

Change file permissions, where `mode` is a permission string as returned by `os/perm-string`, or an integer as returned by `os/perm-int`. When `mode` is an integer, it is interpreted as a Unix permission value, best specified in octal, like 8r666 or 8r400. Windows will not differentiate between user, group, and other permissions, and thus will combine all of these permissions. Returns nil.Unsupported on plan9.

## `os/clock`

Function: `(os/clock &opt clock as)`

Return the current time of the requested clock source.

The `clock` argument selects the clock source to use; when not specified the default is `:realtime`:

\* `:realtime` - Return the real (i.e., wall-clock) time. This clock is affected by discontinuous jumps in the system time. \* `:monotonic` - Return the number of whole + fractional seconds since some fixed point in time. The clock is guaranteed to be non-decreasing in real time. \* `:cputime` - Return the CPU time consumed by this process (i.e. all threads in the process).

The `as` argument selects the type of output; when not specified the default is `:double`:

\* `:double` - Return the number of seconds + fractional seconds as a double. \* `:int` - Return the number of seconds as an integer. \* `:tuple` - Return a 2-tuple of integers `[seconds nanoseconds]`.

## `os/compiler`

Function: `(os/compiler)`

Get the compiler used to compile the interpreter. Returns one of:

\* :gcc

\* :clang

\* :msvc

\* :kencc

\* :unknown

## `os/cpu-count`

Function: `(os/cpu-count &opt dflt)`

Get an approximate number of CPUs available on for this process to use. If unable to get an approximation, will return a default value dflt.

## `os/cryptorand`

Function: `(os/cryptorand n &opt buf)`

Get or append `n` bytes of good quality random data provided by the OS. Returns a new buffer or `buf`.

## `os/cwd`

Function: `(os/cwd)`

Returns the current working directory.

## `os/date`

Function: `(os/date &opt time local)`

Returns the given time as a date struct, or the current time if `time` is not given. Date is given in UTC unless `local` is truthy, in which case the date is formatted for the local timezone. Returns a struct with following key-value pairs. Note that all numbers are 0-indexed.

\* `:seconds` - number of seconds \[0-61] \* `:minutes` - number of minutes \[0-59] \* `:hours` - number of hours \[0-23] \* `:month-day` - day of month \[0-30] \* `:month` - month of year \[0, 11] \* `:year` - years since year 0 (e.g. 2019) \* `:week-day` - day of the week \[0-6] \* `:year-day` - day of the year \[0-365] \* `:dst` - if Day Light Savings is in effect

The local timezone can be set by setting the `TZ` environment variable. See `tzset()` (`<time.h>`) or `_tzset()` (`<time.h>`) for further details.

## `os/dir`

Function: `(os/dir dir &opt arr)`

Enumerate files and subdirectories in a directory `dir`. Returns an array of paths relative to `dir` with only the file or directory name with no prefix. If an array `arr` is specified, append paths to it instead of creating a new array.

## `os/environ`

Function: `(os/environ)`

Get a copy of the OS environment table.

## `os/execute`

Function: `(os/execute args &opt flags env)`

Execute a program on the system and return the exit code. `args` is an array/tuple of strings. The first string is the name of the program and the remainder are arguments passed to the program. `flags` is a keyword made from the following characters that modifies how the program executes: \* :e - enables passing an environment to the program. Without 'e', the current environment is inherited. \* :p - allows searching the current PATH for the program to execute. Without this flag, the first element of `args` must be an absolute path. \* :x - raises error if exit code is non-zero. \* :d - prevents the garbage collector terminating the program (if still running) and calling the equivalent of `os/proc-wait` (allows zombie processes). `env` is a table/struct mapping environment variables to values. It can also contain the keys :in, :out, and :err, which allow redirecting stdio in the subprocess. :in, :out, and :err should be core/file or core/stream values. If core/stream values are used, the caller is responsible for ensuring pipes do not cause the program to block and deadlock.

## `os/exit`

Function: `(os/exit &opt x force)`

Exit from janet with an exit code equal to x. If x is not an integer, the exit with status equal the hash of x. If `force` is truthy will exit immediately and skip cleanup code.

## `os/getenv`

Function: `(os/getenv variable &opt dflt)`

Get the string value of an environment variable.

## `os/getpid`

Function: `(os/getpid)`

Get the process ID of the current process.

## `os/isatty`

Function: `(os/isatty &opt file)`

Returns true if `file` is a terminal. If `file` is not specified, it will default to standard output.

## `os/link`

Function: `(os/link oldpath newpath &opt symlink)`

Create a link at newpath that points to oldpath and returns nil. Iff symlink is truthy, creates a symlink. Iff symlink is falsey or not provided, creates a hard link. Does not work on Windows or Plan 9.

## `os/lstat`

Function: `(os/lstat path &opt tab-or-kwd)`

Like `os/stat`, but doesn't follow symlinks.

## `os/mkdir`

Function: `(os/mkdir path)`

Create a new directory. The path will be relative to the current directory if relative, otherwise it will be an absolute path. Returns true if the directory was created, false if the directory already exists, and errors otherwise.

## `os/mktime`

Function: `(os/mktime date-struct &opt local)`

Get the broken down date-struct time expressed as the number of seconds since January 1, 1970, the Unix epoch. Returns a real number. Date is given in UTC unless `local` is truthy, in which case the date is computed for the local timezone.

Inverse function to os/date.

## `os/open`

Function: `(os/open path &opt flags mode)`

Create a stream from a file, like the POSIX open system call. Returns a new stream. `mode` should be a file mode as passed to `os/chmod`, but only if the create flag is given. The default mode is 8r666.

Allowed flags are as follows:

\* :r - open this file for reading \* :w - open this file for writing \* :c - create a new file (`O_CREATE`) \* :e - fail if the file exists (`O_EXCL`) \* :t - shorten an existing file to length 0 (`O_TRUNC`) \* :a - append to a file (`O_APPEND` on posix, `FILE_APPEND_DATA` on windows)

Posix-only flags:

\* :x - `O_SYNC` \* :C - `O_NOCTTY` \* :N - Turn off `O_NONBLOCK` and disable ev reading/writing

Windows-only flags:

\* :R - share reads (`FILE_SHARE_READ`) \* :W - share writes (`FILE_SHARE_WRITE`) \* :D - share deletes (`FILE_SHARE_DELETE`) \* :H - `FILE_ATTRIBUTE_HIDDEN` \* :O - `FILE_ATTRIBUTE_READONLY` \* :F - `FILE_ATTRIBUTE_OFFLINE` \* :T - `FILE_ATTRIBUTE_TEMPORARY` \* :d - `FILE_FLAG_DELETE_ON_CLOSE` \* :V - Turn off `FILE_FLAG_OVERLAPPED` and disable ev reading/writing \* :I - set `bInheritHandle` on the created file so it can be passed to other processes. \* :b - `FILE_FLAG_NO_BUFFERING`

## `os/perm-int`

Function: `(os/perm-int bytes)`

Parse a 9-character permission string and return an integer that can be used by chmod.

## `os/perm-string`

Function: `(os/perm-string int)`

Convert a Unix octal permission value from a permission integer as returned by `os/stat` to a human readable string, that follows the formatting of Unix tools like `ls`. Returns the string as a 9-character string of r, w, x and - characters. Does not include the file/directory/symlink character as rendered by `ls`.

## `os/pipe`

Function: `(os/pipe &opt flags)`

Create a readable stream and a writable stream that are connected. Returns a two-element tuple where the first element is a readable stream and the second element is the writable stream. `flags` is a keyword set of flags to disable non-blocking settings on the ends of the pipe. This may be desired if passing the pipe to a subprocess with `os/spawn`.

\* :W - sets the writable end of the pipe to a blocking stream. \* :R - sets the readable end of the pipe to a blocking stream.

By default, both ends of the pipe are non-blocking for use with the `ev` module.

## `os/posix-chroot`

Function: `(os/posix-chroot dir)`

Call `chroot` to change the root directory to a directory `dir`. Only supported on POSIX systems.

## `os/posix-exec`

Function: `(os/posix-exec args &opt flags env)`

Use the execvpe or execve system calls to replace the current process with an interface similar to os/execute. However, instead of creating a subprocess, the current process is replaced. Is not supported on Windows, and does not allow redirection of stdio.

## `os/posix-fork`

Function: `(os/posix-fork)`

Make a `fork` system call and create a new process. Return nil if in the new process, otherwise a core/process object (as returned by os/spawn). Not supported on all systems (POSIX and Plan 9 only).

## `os/proc-close`

Function: `(os/proc-close proc)`

Close pipes created for subprocess `proc` by `os/spawn` if they have not been closed. Then, if `proc` is not being waited for, wait. If this function waits, when `proc` completes, return the exit code of `proc`. Otherwise, return nil.

## `os/proc-kill`

Function: `(os/proc-kill proc &opt wait which)`

Kill the subprocess `proc` by sending SIGKILL to it on POSIX systems, or by closing the process handle on Windows. If `proc` has already completed, raise an error. If `wait` is truthy, waits for `proc` to complete and return the exit code (this raises an error if `proc` is being waited for). Otherwise, return `proc`. Optional argument `which` is a keyword named after its C counterpart but in lowercase with the leading SIG stripped. If `which` is provided, the corresponding signal is sent instead of SIGKILL. `which` is ignored on Windows.

## `os/proc-wait`

Function: `(os/proc-wait proc)`

Suspend the current fiber until the subprocess `proc` completes. Once `proc` completes, return the exit code of `proc`. If called more than once on the same core/process value, will raise an error. When creating subprocesses using `os/spawn`, this function should be called on the returned value to avoid zombie processes.

## `os/readlink`

Function: `(os/readlink path)`

Read the contents of a symbolic link. Does not work on Windows.

## `os/realpath`

Function: `(os/realpath path)`

Get the absolute path for a given path, following ../, ./, and symlinks. Returns an absolute path as a string.

## `os/rename`

Function: `(os/rename oldname newname)`

Rename a file on disk to a new path. Returns nil.

## `os/rm`

Function: `(os/rm path)`

Delete a file. Returns nil.

## `os/rmdir`

Function: `(os/rmdir path)`

Delete a directory. The directory must be empty to succeed.

## `os/setenv`

Function: `(os/setenv variable value)`

Set an environment variable.

## `os/setlocale`

Function: `(os/setlocale &opt locale category)`

Set the system locale, which affects how dates and numbers are formatted. Passing nil to locale will return the current locale. Category can be one of:

\* :all (default) \* :collate \* :ctype \* :monetary \* :numeric \* :time

Returns the new locale if set successfully, otherwise nil. Note that this will affect other functions such as `os/strftime` and even `printf`.

## `os/shell`

Function: `(os/shell str)`

Pass a command string `str` directly to the system shell. Prefer `os/execute` in most cases.

## `os/sigaction`

Function: `(os/sigaction which &opt handler interrupt-interpreter)`

Add a signal handler for a given action. Use nil for the `handler` argument to remove a signal handler. All signal handlers are the same as supported by `os/proc-kill`.

## `os/sleep`

Function: `(os/sleep sec)`

Suspend current thread for `sec` seconds. `sec` can be a number with a fractional part. Returns nil.

## `os/spawn`

Function: `(os/spawn args &opt flags env)`

Execute a program on the system and return a core/process value representing the spawned subprocess. Takes the same arguments as `os/execute` but does not wait for the subprocess to complete. Unlike `os/execute`, the value `:pipe` can be used for :in, :out and :err keys in `env`. If used, the returned core/process will have a writable stream in the :in field and readable streams in the :out and :err fields. On non-Windows systems, the subprocess PID will be in the :pid field. The caller is responsible for waiting on the process (e.g. by calling `os/proc-wait` on the returned core/process value) to avoid creating zombie process. After the subprocess completes, the exit value is in the :return-code field. If `flags` includes 'x', a non-zero exit code will cause a waiting fiber to raise an error. The use of `:pipe` may fail if there are too many active file descriptors. The caller is responsible for closing pipes created by `:pipe` (either individually or using `os/proc-close`). Similar to `os/execute`, the caller is responsible for ensuring pipes do not cause the program to block and deadlock. As a special case, the stream passed to `:err` can be the keyword `:out` to redirect stderr to stdout in the subprocess.

## `os/stat`

Function: `(os/stat path &opt tab-or-kwd)`

Gets information about a file or directory. Returns a table unless the second argument `tab-or-kwd` is a keyword, in which case it returns only that field/value from `stat()`. If `tab-or-kwd` is a table, reuses it as basis of the returned table. If the file or directory does not exist, returns nil. The keys are:

\* `:dev` - device that the file is on \* `:mode` - type of file, one of `:file`, `:directory`, `:block`, `:character`, `:fifo`, `:socket`, `:link`, or `:other` \* `:int-permissions` - a Unix permission integer like 8r744 \* `:permissions` - a Unix permission string like "rwxr--r--" \* `:uid` - file uid \* `:gid` - file gid \* `:nlink` - number of links to file \* `:rdev` - real device of file. 0 on Windows \* `:size` - size of file in bytes \* `:blocks` - number of blocks in file. 0 on Windows \* `:blocksize` - size of blocks in file. 0 on Windows \* `:accessed` - timestamp when file last accessed \* `:changed` - timestamp when file last changed (permissions changed) \* `:modified` - timestamp when file last modified (content changed)

## `os/strftime`

Function: `(os/strftime fmt &opt time local)`

Format the given time as a string, or the current time if `time` is not given. The time is formatted according to the same rules as the ISO C89 function `strftime()`. The time is formatted in UTC unless `local` is truthy, in which case the date is formatted for the local timezone. The local timezone can be set by setting the `TZ` environment variable. See `tzset()` (`<time.h>`) or `_tzset()`(`<time.h>`) for further details.

## `os/symlink`

Function: `(os/symlink oldpath newpath)`

Create a symlink from oldpath to newpath, returning nil. Same as `(os/link oldpath newpath true)`.

## `os/time`

Function: `(os/time)`

Get the current time expressed as the number of whole seconds since January 1, 1970, the Unix epoch. Returns a real number.

## `os/touch`

Function: `(os/touch path &opt actime modtime)`

Update the access time and modification times for a file. By default, sets times to the current time.

## `os/umask`

Function: `(os/umask mask)`

Set a new umask, returns the old umask.

## `os/which`

Function: `(os/which &opt test)`

Check the current operating system. If `test` is nil or unset, Returns one of:

\* :windows

\* :mingw

\* :cygwin

\* :macos

\* :web - Web assembly (emscripten)

\* :linux

\* :hurd

\* :freebsd

\* :openbsd

\* :netbsd

\* :dragonfly

\* :bsd

\* :posix - A POSIX compatible system (default)

May also return a custom keyword specified at build time. Is `test` is truthy, will check if the current operating system equals `test` and return true if they are the same, false otherwise.

# The parser module

## `parser/byte`

Function: `(parser/byte parser b)`

Input a single byte `b` into the parser byte stream. Returns the parser.

## `parser/clone`

Function: `(parser/clone p)`

Creates a deep clone of a parser that is identical to the input parser. This cloned parser can be used to continue parsing from a good checkpoint if parsing later fails. Returns a new parser.

## `parser/consume`

Function: `(parser/consume parser bytes &opt index)`

Input bytes into the parser and parse them. Will not throw errors if there is a parse error. Starts at the byte index given by `index`. Returns the number of bytes read.

## `parser/eof`

Function: `(parser/eof parser)`

Indicate to the parser that the end of file was reached. This puts the parser in the :dead state.

## `parser/error`

Function: `(parser/error parser)`

If the parser is in the error state, returns the message associated with that error. Otherwise, returns nil. Also flushes the parser state and parser queue, so be sure to handle everything in the queue before calling `parser/error`.

## `parser/flush`

Function: `(parser/flush parser)`

Clears the parser state and parse queue. Can be used to reset the parser if an error was encountered. Does not reset the line and column counter, so to begin parsing in a new context, create a new parser.

## `parser/has-more`

Function: `(parser/has-more parser)`

Check if the parser has more values in the value queue.

## `parser/insert`

Function: `(parser/insert parser value)`

Insert a value into the parser. This means that the parser state can be manipulated in between chunks of bytes. This would allow a user to add extra elements to arrays and tuples, for example. Returns the parser.

## `parser/new`

Function: `(parser/new)`

Creates and returns a new parser object. Parsers are state machines that can receive bytes and generate a stream of values.

## `parser/produce`

Function: `(parser/produce parser &opt wrap)`

Dequeue the next value in the parse queue. Will return nil if no parsed values are in the queue, otherwise will dequeue the next value. If `wrap` is truthy, will return a 1-element tuple that wraps the result. This tuple can be used for source-mapping purposes.

## `parser/state`

Function: `(parser/state parser &opt key)`

Returns a representation of the internal state of the parser. If a key is passed, only that information about the state is returned. Allowed keys are:

\* :delimiters - Each byte in the string represents a nested data structure. For example, if the parser state is '(\["', then the parser is in the middle of parsing a string inside of square brackets inside parentheses. Can be used to augment a REPL prompt.

\* :frames - Each table in the array represents a 'frame' in the parser state. Frames contain information about the start of the expression being parsed as well as the type of that expression and some type-specific information.

## `parser/status`

Function: `(parser/status parser)`

Gets the current status of the parser state machine. The status will be one of:

\* :pending - a value is being parsed.

\* :error - a parsing error was encountered.

\* :root - the parser can either read more values or safely terminate.

## `parser/where`

Function: `(parser/where parser &opt line col)`

Returns the current line number and column of the parser's internal state. If line is provided, the current line number of the parser is first set to that value. If column is also provided, the current column number of the parser is also first set to that value.

# The peg module

## `peg/compile`

Function: `(peg/compile peg)`

Compiles a peg source data structure into a \<core/peg>. This will speed up matching if the same peg will be used multiple times. `(dyn :peg-grammar)` replaces `default-peg-grammar` for the grammar of the peg.

## `peg/find`

Function: `(peg/find peg text &opt start & args)`

Find first index where the peg matches in text. Returns an integer, or nil if not found.

## `peg/find-all`

Function: `(peg/find-all peg text &opt start & args)`

Find all indexes where the peg matches in text. Returns an array of integers.

## `peg/match`

Function: `(peg/match peg text &opt start & args)`

Match a Parsing Expression Grammar to a byte string and return an array of captured values. Returns nil if text does not match the language defined by peg. The syntax of PEGs is documented on the Janet website.

## `peg/replace`

Function: `(peg/replace peg subst text &opt start & args)`

Replace first match of `peg` in `text` with `subst`, returning a new buffer. The peg does not need to make captures to do replacement. If `subst` is a function, it will be called with the matching text followed by any captures. If no matches are found, returns the input string in a new buffer.

## `peg/replace-all`

Function: `(peg/replace-all peg subst text &opt start & args)`

Replace all matches of `peg` in `text` with `subst`, returning a new buffer. The peg does not need to make captures to do replacement. If `subst` is a function, it will be called with the matching text followed by any captures.

# The string module

## `string/ascii-lower`

Function: `(string/ascii-lower str)`

Returns a new string where all bytes are replaced with the lowercase version of themselves in ASCII. Does only a very simple case check, meaning no unicode support.

## `string/ascii-upper`

Function: `(string/ascii-upper str)`

Returns a new string where all bytes are replaced with the uppercase version of themselves in ASCII. Does only a very simple case check, meaning no unicode support.

## `string/bytes`

Function: `(string/bytes str)`

Returns a tuple of integers that are the byte values of the string.

## `string/check-set`

Function: `(string/check-set set-bytes bytes)`

Checks that only bytes from `set-bytes` are contained in `bytes`. Returns true if all bytes in `bytes` appear in `set-bytes` or false if at least one byte in `bytes` does not appear in `set-bytes`. Both arguments are bytes types.

## `string/find`

Function: `(string/find patt str &opt start)`

Searches for the first instance of pattern `patt` in string `str`. Returns the index of the first character in `patt` if found, otherwise returns nil. Search begins from `start` if provided.

## `string/find-all`

Function: `(string/find-all patt str &opt start)`

Searches for all instances of pattern `patt` in string `str`. Returns an array of all indices of found patterns. Overlapping instances of the pattern are counted individually, meaning a byte in `str` may contribute to multiple found patterns. Search begins from `start` if provided.

## `string/format`

Function: `(string/format fmt & args)`

Similar to C's `snprintf()`, but specialized for working with Janet values. Returns a new string.

The following conversion specifiers are supported (upper case variants generate upper case output):

\* `c` - ASCII character \* `d`, `i` - integer, formatted as a decimal number \* `x`, `X` - integer, formatted as a hexadecimal number \* `o` - integer, formatted as an octal number \* `f`, `F` - floating point number, formatted as a decimal number \* `e`, `E` - floating point number, formatted in scientific notation \* `g`, `G` - floating point number, formatted in its shortest form \* `a`, `A` - floating point number, formatted as a hexadecimal number \* `s` - formatted as a string, precision indicates padding and maximum length \* `t` - emit the type of the given value \* `v` - format with `describe` \* `V` - format with `string` \* `j` - format to jdn (Janet data notation)

The following conversion specifiers are used for "pretty-printing", where the upper case variants generate colored output. These specifiers can take a precision argument to specify the maximum nesting depth to print. The multiline specifiers can also take a width argument, which defaults to 80 columns.

\* `p`, `P` - pretty format, truncating if needed \* `m`, `M` - pretty format without truncating \* `q`, `Q` - pretty format on one line, truncating if needed \* `n`, `N` - pretty format on one line without truncation

## `string/from-bytes`

Function: `(string/from-bytes & byte-vals)`

Creates a string from integer parameters with byte values. All integers will be coerced to the range of 1 byte 0-255.

## `string/has-prefix?`

Function: `(string/has-prefix? pfx str)`

Tests whether `str` starts with `pfx`.

## `string/has-suffix?`

Function: `(string/has-suffix? sfx str)`

Tests whether `str` ends with `sfx`.

## `string/join`

Function: `(string/join parts &opt sep)`

Joins an array of strings into one string, optionally separated by a separator string `sep`.

## `string/repeat`

Function: `(string/repeat bytes n)`

Returns a string that is `n` copies of `bytes` concatenated.

## `string/replace`

Function: `(string/replace patt subst str)`

Replace the first occurrence of `patt` with `subst` in the string `str`. If `subst` is a function, it will be called with `patt` only if a match is found, and should return the actual replacement text to use. Will return the new string if `patt` is found, otherwise returns `str`.

## `string/replace-all`

Function: `(string/replace-all patt subst str)`

Replace all instances of `patt` with `subst` in the string `str`. Overlapping matches will not be counted, only the first match in such a span will be replaced. If `subst` is a function, it will be called with `patt` once for each match, and should return the actual replacement text to use. Will return the new string if `patt` is found, otherwise returns `str`.

## `string/reverse`

Function: `(string/reverse str)`

Returns a string that is the reversed version of `str`.

## `string/slice`

Function: `(string/slice bytes &opt start end)`

Returns a string based on a range of a byte sequence `bytes`. The range is specified by optional index arguments `start` and `end` defaulting to 0 and the length of `bytes` respectively. When non-negative, `start` is inclusive and `end` is exclusive, i.e. \[`start`, `end`), and their values can range from 0 through the length of `bytes`. When negative, `start` is exclusive and `end` is inclusive, i.e. (`start`, `end`], and their values can range from the negative of one more than the length of `bytes` through -1. If `start` or `end` is out of range, an error is raised.

## `string/split`

Function: `(string/split sep str &opt start limit)`

Splits a string `str` with separator `sep` and returns an array of substrings. The substrings will not contain `sep`. If `sep` is not found, the returned array will have one element. Will start searching for `sep` at the index `start` (if provided), and return up to a maximum of `limit` results (if provided).

## `string/trim`

Function: `(string/trim str &opt bytes)`

Trim leading and trailing whitespace from a byte sequence `str`. If argument `bytes` is provided, treat only characters in `bytes` as whitespace.

## `string/triml`

Function: `(string/triml str &opt bytes)`

Trim leading whitespace from a byte sequence `str`. If argument `bytes` is provided, treat only characters in `bytes` as whitespace.

## `string/trimr`

Function: `(string/trimr str &opt bytes)`

Trim trailing whitespace from a byte sequence `str`. If argument `bytes` is provided, treat only characters in `bytes` as whitespace.

# The struct module

## `struct/getproto`

Function: `(struct/getproto st)`

Return the prototype of a struct, or nil if it doesn't have one.

## `struct/proto-flatten`

Function: `(struct/proto-flatten st)`

Convert a struct with prototypes to a struct with no prototypes by merging all key value pairs from recursive prototypes into one new struct.

## `struct/rawget`

Function: `(struct/rawget st key)`

Gets a value from a struct `st` without looking at the prototype struct. If `st` does not contain the key directly, the function will return nil without checking the prototype. Returns the value in the struct.

## `struct/to-table`

Function: `(struct/to-table st &opt recursive)`

Convert a struct to a table. If recursive is true, also convert the table's prototypes into the new struct's prototypes as well.

## `struct/with-proto`

Function: `(struct/with-proto proto & ksvs)`

Create a struct using the `proto` argument as the struct's prototype. `ksvs` are as in the `struct` function.

# The symbol module

## `symbol/slice`

Function: `(symbol/slice bytes &opt start end)`

Same as `string/slice`, but returns a symbol.

# The table module

## `table/clear`

Function: `(table/clear tab)`

Remove all key-value pairs in a table and return the modified table `tab`.

## `table/clone`

Function: `(table/clone tab)`

Create a copy of a table. Updates to the new table will not change the old table, and vice versa.

## `table/getproto`

Function: `(table/getproto tab)`

Get the prototype table of a table. Returns nil if the table has no prototype, otherwise returns the prototype.

## `table/new`

Function: `(table/new capacity)`

Creates a new empty table with pre-allocated memory for `capacity` entries. This means that if one knows the number of entries going into a table on creation, extra memory allocation can be avoided. Returns the new table.

## `table/proto-flatten`

Function: `(table/proto-flatten tab)`

Create a new table that is the result of merging all prototypes into a new table.

## `table/rawget`

Function: `(table/rawget tab key)`

Gets a value from a table `tab` without looking at the prototype table. If `tab` does not contain the key directly, the function will return nil without checking the prototype. Returns the value in the table.

## `table/setproto`

Function: `(table/setproto tab proto)`

Set the prototype of a table. Returns the original table `tab`.

## `table/to-struct`

Function: `(table/to-struct tab &opt proto)`

Return a struct based on a table `tab`. If given, the optional argument `proto` specifies the new struct's prototype. Note that if `proto` is not specified, the new struct will not have a prototype.

## `table/weak`

Function: `(table/weak capacity)`

Creates a new empty table with weak references to keys and values. Similar to `table/new`. Returns the new table.

## `table/weak-keys`

Function: `(table/weak-keys capacity)`

Creates a new empty table with weak references to keys and normal references to values. Similar to `table/new`. Returns the new table.

## `table/weak-values`

Function: `(table/weak-values capacity)`

Creates a new empty table with normal references to keys and weak references to values. Similar to `table/new`. Returns the new table.

# The tuple module

## `tuple/brackets`

Function: `(tuple/brackets & xs)`

Creates a new bracketed tuple containing the elements xs.

## `tuple/join`

Function: `(tuple/join & parts)`

Create a tuple by joining together other tuples and arrays.

## `tuple/setmap`

Function: `(tuple/setmap tup line col)`

Set the sourcemap metadata on a tuple, `tup`. `line` and `col` should be integers.

## `tuple/slice`

Function: `(tuple/slice ind &opt start end)`

Returns a tuple based on a range of an indexed type `ind`. The range is specified by optional index arguments `start` and `end` defaulting to 0 and the length of `ind` respectively. When non-negative, `start` is inclusive and `end` is exclusive, i.e. \[`start`, `end`), and their values can range from 0 through the length of `ind`. When negative, `start` is exclusive and `end` is inclusive, i.e. (`start`, `end`], and their values can range from the negative of one more than the length of `ind` through -1. If `start` or `end` is out of range, an error is raised.

## `tuple/sourcemap`

Function: `(tuple/sourcemap tup)`

Returns the sourcemap metadata attached to a tuple `tup`, which is another tuple `[line column]`.

## `tuple/type`

Function: `(tuple/type tup)`

Checks how the tuple was constructed. Will return the keyword :brackets if the tuple was parsed with brackets, and :parens otherwise. The two types of tuples will behave the same most of the time, but will print differently and be treated differently by the compiler.

