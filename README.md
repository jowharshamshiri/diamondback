# diamondback

Reads JavaScript into a syntax tree: scripts, modules and the bodies of functions, with the place of every node and the standard's early
errors. It is for Rattle programs that check, search, translate or run JavaScript.

```rattle
use diamondback::{Kind, Step, SyntaxError, parse_script};

/// The names of the functions that a script declares, anywhere in it.
fn functions(source: &[u8]) -> Result<Vec<String>, SyntaxError> {
    let tree = parse_script(source)?;
    let mut names: Vec<String> = Vec::new();
    for step in tree.root().walk() {
        if let Step::Enter(node) = step {
            if let Kind::Function { name: Some(name), .. } = node.kind() {
                if let Kind::Identifier(name) = name.kind() {
                    names.push(String::from(name));
                }
            }
        }
    }
    Ok(names)
}

// functions(b"function a() { return function b() {} }") is Ok of ["a", "b"].
// functions(b"let a; let a") is an error: "a name declared twice at byte 11".
```

## Interface

```rattle
pub const MAX_DEPTH: u32 = 3000;
pub const MAX_SOURCE: usize = 1 << 30;

pub fn parse_script(source: &[u8]) -> Result<Tree, SyntaxError>;
pub fn parse_module(source: &[u8]) -> Result<Tree, SyntaxError>;
pub fn position(source: &[u8], at: usize) -> Position;
pub fn is_identifier_start(c: char) -> bool;
pub fn is_identifier_part(c: char) -> bool;
pub fn is_white_space(c: char) -> bool;

pub struct Options { /* private */ }        // Clone, Debug
impl Options {
    pub fn new() -> Options;
    pub fn max_depth(self, steps: u32) -> Options;
    pub fn allow_surrogates(self) -> Options;
    pub fn keep_tokens(self) -> Options;
    // For the source of a direct eval, which inherits these from the code around the call:
    pub fn strict(self) -> Options;
    pub fn allow_new_target(self) -> Options;
    pub fn allow_super_property(self) -> Options;
    pub fn allow_super_call(self) -> Options;
    pub fn forbid_arguments(self) -> Options;
    pub fn private_names(self, names: &[&str]) -> Options;

    pub fn parse_script(&self, source: &[u8]) -> Result<Tree, SyntaxError>;
    pub fn parse_module(&self, source: &[u8]) -> Result<Tree, SyntaxError>;
    pub fn parse_function(&self, kind: FunctionKind, parameters: &[u8], body: &[u8]) -> Result<Function, SyntaxError>;
}
pub enum FunctionKind { Normal, Generator, Async, AsyncGenerator }

pub struct Function { /* private */ }       // source, tree, into_parts
pub struct Tree { /* private */ }
impl Tree {
    pub fn root(&self) -> Node<'_>;
    pub fn len(&self) -> usize;
    pub fn node(&self, index: usize) -> Option<Node<'_>>;
    pub fn tokens(&self) -> &[Token];
    pub fn comments(&self) -> &[Comment];
}

pub struct Node<'t> { /* private */ }       // Clone, Copy
impl<'t> Node<'t> {
    pub fn kind(self) -> Kind<'t>;
    pub fn start(self) -> usize;
    pub fn end(self) -> usize;
    pub fn index(self) -> usize;
    pub fn walk(self) -> Walk<'t>;          // an Iterator of Step<'t>
}
pub enum Step<'t> { Enter(Node<'t>), Leave(Node<'t>) }
pub struct Nodes<'t> { /* private */ }      // Clone, Copy: len, is_empty, get; an Iterator of Node<'t>
pub enum Kind<'t> { /* below */ }           // Clone, Copy
pub struct Name<'t> { /* private */ }       // text, start, end; Clone, Copy

pub struct Token { /* private */ }          // kind, start, end
pub enum TokenKind { Name, PrivateName, Punctuator, Number, BigInt, String, Template, RegExp }
pub struct Comment { /* private */ }        // start, end, is_block
pub struct Position { /* private */ }       // line, column
pub struct Span { pub start: usize, pub end: usize }

pub struct SyntaxError { /* private */ }    // kind, offset; Clone, Copy, Debug, PartialEq, Eq, Display, Error
pub enum SyntaxErrorKind { /* below */ }
```

## What each does

**Reading.** `parse_script` and `parse_module` take a whole source in UTF-8. The tree owns all it needs, so the source can go. Every place, in
a node, a token or an error, is a byte of the source, counted from 0; `position` turns one into a line and a column. It goes
through the source from its start on each call.

**Going through a tree.** `Node::kind` says what a node is and gives its parts, by name:

| | Kinds |
|---|---|
| Whole sources | `Script`, `Module` |
| Names and literals | `Identifier`, `Number`, `BigInt`, `String`, `Boolean`, `Null`, `RegExp`, `Template` with its `TemplatePart`s, `TaggedTemplate`, `Array`, `Hole`, `Object`, `Property` |
| Functions and classes | `Function`, by whatever syntax, `Class`, `Member`, `PrivateName`, `StaticBlock` |
| Other expressions | `This`, `Super`, `NewTarget`, `ImportMeta`, `Unary`, `Update`, `Binary`, `Logical`, `PrivateIn`, `Assign`, `Conditional`, `Call`, `New`, `Dot`, `Index`, `PrivateDot`, `OptionalChain`, `ImportCall`, `Sequence`, `Parenthesized`, `Spread`, `Yield`, `Await` |
| Patterns | `ArrayPattern`, `ObjectPattern`, `Default`, `Rest` |
| Statements | `Empty`, `Debugger`, `Expression`, `Block`, `Declaration`, `Declarator`, `If`, `For`, `ForIn`, `ForOf`, `While`, `DoWhile`, `With`, `Break`, `Continue`, `Return`, `Throw`, `Switch`, `Case`, `Labeled`, `Try` |
| Items of a module | `Import`, `ImportBinding`, `ExportNames`, `ExportBinding`, `ExportAll`, `ExportDefault`, `ExportDeclaration`, `Attribute` |

A name that is no node of its own, as `b` in `a.b` or a label, is a `Name`: its text and its place.

`Node::walk` goes through a node and all below it in the order of the source, without recursion. `Node::index` is a number below
`Tree::len`, for a table of your own that says something of each node.

**Strings are `&[u16]`.** A JavaScript string is a sequence of 16-bit units and can hold half of a surrogate pair, as `"\ud83d"` does, which no
UTF-8 text can. `String::from_utf16(units)` gives the text, or an error if there is none. The same holds for the parts of a template. Names
are `&str`.

**A BigInt** is given as its digits and their radix, since its value can be of any size: `BigInt::from_text(digits, radix)` of the can
`mathcan` takes them.

**A regular expression's pattern is not checked.** diamondback finds where it ends, and checks its flags. `/(/` is read, though it is an
early error of the standard: whoever compiles the pattern has to refuse it.

**`parse_function`** reads what the `Function` constructor is given. `Function::source` is the text that the standard makes of the two,
`function anonymous(` and so on, in which the tree's places are.

**`allow_surrogates`** takes a surrogate in the source in its three-byte form, as the text given to `eval` can hold one.

### Errors

Reading stops at the first error. That a source is not UTF-8 is found before anything else.

| `SyntaxErrorKind` | |
|---|---|
| `InvalidUtf8` | The source is not UTF-8. This is checked first, for the whole source. |
| `TooLong` | The source is longer than `MAX_SOURCE`, or its tree has more parts than 32 bits number. |
| `TooDeep` | Nesting deeper than the limit. |
| `UnexpectedCharacter` | A character that begins no token. |
| `UnexpectedToken` | A token that the grammar does not allow there, or the end of the source. |
| `UnexpectedLineTerminator` | A line that ends where the grammar does not allow it: after `throw`. |
| `UnterminatedComment` | A comment that is not closed. |
| `UnterminatedString` | A string that is not closed on its line. |
| `UnterminatedTemplate` | A template that is not closed. |
| `UnterminatedRegExp` | A regular expression that is not closed on its line. |
| `InvalidEscape` | An escape that is not allowed there. |
| `InvalidTemplateEscape` | A template with an escape that only a tagged template may have. |
| `InvalidNumber` | A number that is not written as the grammar has it, its separators included. |
| `IdentifierAfterNumber` | A letter or a digit right after a number. |
| `InvalidFlags` | A regular expression whose flags are not each one of `dgimsuvy`, once, or are both `u` and `v`, or hold an escape. |
| `ReservedWord` | A reserved word, or a word that strict code reserves, used as a name. |
| `EscapedKeyword` | A keyword written with an escape. |
| `InvalidTarget` | Something that cannot be assigned to, or a pattern that is none. |
| `InvalidInitializer` | An initializer where none may be, as in `({a = 1})`, a declaration without the one that it needs, or a second `__proto__`. |
| `InvalidRest` | A rest element that is not the last, or that has an initializer. |
| `MixedOperators` | `??` beside `&#124;&#124;` or `&&` without parentheses, or a unary operator before `**`. |
| `YieldOrAwait` | `yield` or `await` where it may not stand. |
| `ReturnOutsideFunction` | `return` outside a function. |
| `InvalidJump` | `break` or `continue` with no statement that it can mean, or with a label that names none. |
| `DuplicateLabel` | A label inside a statement that has the same label. |
| `UnexpectedSuper` | `super` where it may not stand. |
| `UnexpectedNewTarget` | `new.target` outside a function. |
| `UnexpectedImportMeta` | `import.meta` outside a module. |
| `UnexpectedArguments` | `arguments` in the initializer of a class's field or in a static block. |
| `UnexpectedDeclaration` | A declaration where only a statement may stand. |
| `StrictOctal` | An octal number or escape of the old kind, or one such as `08`, in strict code. |
| `StrictDelete` | `delete` of a name in strict code. |
| `StrictWith` | `with` in strict code. |
| `StrictEvalOrArguments` | `eval` or `arguments` bound or assigned in strict code. |
| `StrictParameters` | `"use strict"` in a function whose parameters are not all plain names. |
| `DuplicateParameter` | Two parameters of one name, where that is not allowed. |
| `InvalidClassMember` | A second constructor, a constructor or `prototype` of a kind that may not be, `#constructor`, or a private name declared twice. |
| `UndeclaredPrivateName` | A private name that no class around it declares. |
| `Redeclaration` | A name declared again where that is not allowed. |
| `InvalidModuleItem` | `import` or `export` out of place, a name exported twice, or an attribute given twice. |
| `UndeclaredExport` | The export of a name that the module does not declare. |

## Limits

- **Nesting.** The parser calls itself as the source nests, and stops at `MAX_DEPTH` steps of the grammar with `TooDeep`. That is 373
  levels of parentheses, 597 of functions, or 1,494 of `a ? b : …`. `max_depth` lowers the limit.
- **Stack.** At that limit the parser takes at most 1.0 MiB of stack in the programs that rack builds, and 1.3 MiB in one built with `o3 = True`,
  measured for 33 ways of nesting; deeper sources take no more. So a thread with 2 MiB is enough, and one of the can's tests runs on such a thread.
  A build with the compiler's `baseline` generator, which only Bazel files of your own can ask for, needs up to 8.8 MiB: there, lower
  `max_depth` or give the thread 16 MiB.
- **Length.** A source has at most `MAX_SOURCE` bytes, 1 GiB.
- **Time** is at most n log n in the source's length for sources of one depth, however many names they have, and grows at most in proportion to
  the depth, which `MAX_DEPTH` limits. TypeScript's compiler, 9.1 MB of JavaScript, takes
  0.17 s on one core of a desktop processor.
- **Memory** grows with the number of nodes. Reading TypeScript's compiler, 878,951 nodes, takes 43 MiB at its peak, 5 times the source,
  which is among them.

## What is proved

`rack build` checks these claims, with Rattle toolchain 0.33.440.

| | Claim |
|---|---|
| Every function and method | **Total**: it ends and never panics, for every input. That does not cover running out of memory or stack. |
| Every index, sum and conversion in them | **In bounds.** |
| `Nodes` and `Walk` | A `for` loop over them **ends**, which a total crate of yours needs to know. |
| Every function and method | Does nothing beside giving its result but **allocate** (`specs/Allows.antt`): no file, clock or device. A crate that proves such a limit of itself can call them. |

`Display` is only in bounds, as std's trait has it.

**Only tested:** that it reads JavaScript. No proof says which sources are accepted, or what tree they give. The tests are:

- Test262's syntax cases at commit `2d7b22ad`, by the rule in `conformance/README.md`: 19,815 files are accepted and 4,136 refused, as each says of
  itself. Two groups are left out: 714 files of proposals that the edition does not have, and 167 that are wrong only in the pattern of a
  regular expression.
- In `src/tests/`, the tree of each kind of node, the clashes of declarations, and each limit.

Rattle is experimental research software: a proof is checked by that toolchain, under the assumptions that the
toolchain's proof report states. A program built with proofs off has only the tests.

## Standard

ECMA-262, 17th edition, June 2026, with all of Annex B's syntax but its regular expressions: octal numbers and escapes of the old kind,
comments that begin with `<!--` and `-->` in a script, functions in blocks, under labels and as the clause of an `if`, a `var` with a catch
parameter's name, an initializer in `for (var a = 1 in b)`, and a call as the target of an assignment in code that is not strict. Names follow
Unicode 17.0.0.

**One departure.** `await` and `yield` are errors in the initializer of a class's field, as in `async function f() { class A { x = await 1 } }`. The
edition's text does not forbid them there, though the initializer runs as a function of its own, which can do neither.

## What it does not do

- It does not check a regular expression's pattern, as said above. A program that must refuse exactly what the standard refuses has to.
- It does not run code or judge it. That a source is read says nothing of whether it is safe to run.
- It does not resolve names to their declarations, and does not write code back.
- It reads no older edition, no proposal, no JSX and no TypeScript.
- It finds one error, and gives no tree of a source that has one.

## Licence

Apache-2.0. The table of characters is made from the Unicode Character Database, under the Unicode License V3, which `NOTICE` holds.
