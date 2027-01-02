#!/bin/bash
# Copyright 2026 The diamondback contributors
# SPDX-License-Identifier: Apache-2.0

# Shows that diamondback's tests find defects: breaks one thing in each of many copies of the can, and checks that the test
# named for it fails. The copies are packages of one build, which runs JOBS actions at a time (default 4).
#
#   tools/mutants.sh WORK [NAME...]
#
# WORK, which must not exist, gets the copies and the logs. NAMEs run only those mutants. The tests run with proofs off,
# since no contract says how the language is read and a proof would accept these defects.

set -euo pipefail
root=$(dirname "$(dirname "$(realpath "$0")")")
[ $# -ge 1 ] || { echo "usage: $0 WORK [NAME...]" >&2; exit 2; }
[ ! -e "$1" ] || { echo "error: $1 exists" >&2; exit 1; }
mkdir -p "$1"
work=$(realpath "$1")
shift
only=" $* "
names=()
tests=()

# copy NAME: a package with the can's code, whose proofs are off.
copy() {
  mkdir "$work/$1"
  cp -r "$root/src" "$root/specs" "$root/proofs" "$work/$1/"
  sed -E 's/^(rattle_library|rattle_test)\($/&\n    proved = False,/' "$root/BUILD.bazel" > "$work/$1/BUILD.bazel"
}

# mutant NAME TEST FILE OLD NEW: OLD must be in FILE exactly once.
mutant() {
  local name=$1 test=$2 file=$3 old=$4 new=$5 source rest
  source=$(cat "$root/src/$file"; echo .)
  source=${source%.}
  rest=${source#*"$old"}
  [ "$rest" != "$source" ] || { echo "error: $name: $file has no such text" >&2; exit 1; }
  [ "${rest#*"$old"}" = "$rest" ] || { echo "error: $name: $file has that text more than once" >&2; exit 1; }
  grep -rF "fn $test()" "$root/src/tests" "$root/src/tests.rt" > /dev/null || { echo "error: $name: there is no test $test" >&2; exit 1; }
  [ "$only" = "  " ] || [[ $only == *" $name "* ]] || return 0
  names+=("$name")
  tests+=("$test")
  copy "$name"
  printf '%s' "${source/"$old"/"$new"}" > "$work/$name/src/$file"
}

cp "$root/MODULE.bazel" "$work/"
copy unbroken

# Characters, numbers and tokens.
mutant class-search section_12_7_names_by_unicode_17 characters.rt \
  $'if starts[middle] <= code {' $'if starts[middle] < code {'
mutant class-part section_12_7_names_by_unicode_17 characters.rt \
  $'_ => class_of(c as u32) & ID_CONTINUE != 0,' $'_ => class_of(c as u32) & ID_START != 0,'
mutant white-bom section_12_2_white_space characters.rt \
  $'\'\\t\' | \'\\x0b\' | \'\\x0c\' | \' \' | \'\\u{feff}\' => true,' $'\'\\t\' | \'\\x0b\' | \'\\x0c\' | \' \' => true,'
mutant number-sticky numeric_literals numbers.rt \
  $'value = value | 1;' $'value = value | 0;'
mutant number-tie numeric_literals numbers.rt \
  $'below == half && kept % 2 == 1' $'below == half'
mutant number-infinite the_largest_numbers_in_hexadecimal numbers.rt \
  $'if exponent > 2045 {' $'if exponent > 2046 {'
mutant separator numeric_literals_refused scan.rt \
  $'if at == from || !is_digit(peek(source, at, 1), radix) {' $'if at == from {'
mutant after-number numeric_literals_refused scan.rt \
  $'if is_identifier_start(c) {' $'if false {'
mutant hexadecimal numeric_literals numbers.rt \
  $'b\'A\'..=b\'F\' => Some(b - b\'A\' + 10),' $'b\'A\'..=b\'F\' => Some(b - b\'A\' + 9),'
mutant octal-escape string_literals scan.rt \
  $'} else if e >= 0x30 && e <= 0x37 {' $'} else if e >= 0x31 && e <= 0x37 {'
mutant template-return templates scan.rt \
  $'raw.push(0x0a);\n            at = if next_byte' $'raw.push(0x0d);\n            at = if next_byte'
mutant regexp-class regular_expressions scan.rt \
  $'} else if c == 0x2f && !in_class {' $'} else if c == 0x2f {'
mutant html-comment html_like_comments lexer.rt \
  $'} else if !lexer.module && line_start && c == 0x2d' $'} else if !lexer.module && c == 0x2d'
mutant module-comment html_like_comments lexer.rt \
  $'} else if !lexer.module && c == 0x3c' $'} else if c == 0x3c'
mutant comment-line trivia_and_line_terminators lexer.rt \
  $'if is_line_terminator(inner) {\n                        newline = true;' $'if is_line_terminator(inner) {'
mutant optional-digit punctuators_by_longest_match lexer.rt \
  $'} else if b == b\'.\' && !(c >= b\'0\' && c <= b\'9\') {' $'} else if b == b\'.\' {'
mutant escaped-name identifiers lexer.rt \
  $'if backslash {\n            escaped = true;' $'if false {\n            escaped = true;'

# Expressions.
mutant power-left sections_13_4_to_13_15_operators expression.rt \
  $'let right_minimum = if op == Op::Exponent { 11 } else { precedence };' $'let right_minimum = precedence;'
mutant minus-right sections_13_4_to_13_15_operators expression.rt \
  $'if precedence <= minimum {' $'if precedence < minimum {'
mutant parameters-only section_13_2_only_an_arrow_makes_parameters_of_parentheses expression.rt \
  $'if arrow_only {\n        require_arrow(p)?;' $'if arrow_only {'
mutant flags-twice regexp_literal_early_errors expression.rt \
  $'if seen & flag != 0 {' $'if false {'
mutant flags-both regexp_literal_early_errors expression.rt \
  $'if seen & 96 == 96 {' $'if false {'
mutant rest-part sections_13_4_to_13_15_operators expression.rt \
  $'slot.flags = slot.flags | ast::PROPERTY_REST;' $'slot.flags = slot.flags;'

mutant binding-pattern section_14_3_3_a_binding_pattern_holds_names_under_defaults_too expression.rt \
  $'return if binding { to_pattern(p, index, ctx, binding, d) } else { Ok(()) };' $'return Ok(());'
mutant binding-default section_14_3_3_a_binding_pattern_holds_names_under_defaults_too expression.rt \
  $'return if binding { to_target(p, node.a, ctx, binding, d) } else { Ok(()) };' $'return Ok(());'
mutant cover-target section_13_2_5_1_a_literal_that_is_no_pattern_keeps_no_initializer expression.rt \
  $'if inner_cover != NONE && tag != Tag::ArrayPattern && tag != Tag::ObjectPattern {' $'if false {'
mutant cover-element section_13_2_5_1_a_literal_that_is_no_pattern_keeps_no_initializer expression.rt \
  $'let may_be_pattern = cover && (tag_of(p, left) == Tag::Array || tag_of(p, left) == Tag::Object);' $'let may_be_pattern = cover;'
mutant cover-heritage section_13_2_5_1_a_literal_that_is_no_pattern_keeps_no_initializer expression.rt \
  $'    if p.first_cover_initializer != NONE {\n        return fail(p.first_cover_initializer' $'    if false {\n        return fail(p.first_cover_initializer'

# Names and declarations.
mutant private-uses a_private_name_is_that_of_a_class_around_it function.rt \
  $'let first_use = p.private_uses.len();' $'let first_use = 0;'
mutant names-equal equal_names_are_one_number_in_a_table_that_grows names.rt \
  $'if self.hashes.get(number as usize) == Some(&hash) && self.bytes(number) == name {' $'if self.hashes.get(number as usize) == Some(&hash) && false {'
mutant names-others names_that_meet_in_the_table_stay_apart names.rt \
  $'if free.is_none() {' $'if false {'
mutant names-hash forty_thousand_names_take_steps_in_proportion names.rt \
  $'hash = (hash ^ b as u64).wrapping_mul(0x0000_0100_0000_01b3);' $'hash = hash ^ b as u64;'
mutant let-let section_14_2_1_lexical_names_are_declared_once scope.rt \
  $'if other.scope == index && !may_repeat {' $'if false {'
mutant let-inner section_14_2_1_lexical_names_are_declared_once scope.rt \
  $'if other.scope == index && !may_repeat {' $'if !may_repeat {'
mutant var-let section_14_2_1_a_var_does_not_pass_a_lexical_name scope.rt \
  $'if var.function == scope.number && var.order > scope.opened {' $'if false {'
mutant var-before section_14_2_1_a_var_does_not_pass_a_lexical_name scope.rt \
  $'if var.function == scope.number && var.order > scope.opened {' $'if var.function == scope.number {'
mutant var-restored section_14_2_1_a_var_does_not_pass_a_lexical_name scope.rt \
  $'*slot = before;' $'*slot = NO_VAR;'
mutant var-function section_14_2_1_a_var_does_not_pass_a_lexical_name scope.rt \
  $'if binding.scope < scope.function {' $'if false {'
mutant catch-var annex_b_3_4_catch_parameters statement.rt \
  $'if tag_of(p, parameter) == Tag::Identifier { scope::Kind::Catch }' $'if true { scope::Kind::Catch }'
mutant block-functions annex_b_3_2_functions_in_blocks function.rt \
  $'if is_special || ctx.strict {' $'if is_special {'
mutant module-functions section_16_2_1_names_of_a_module function.rt \
  $'if p.scopes.is_function() && !is_module_item {' $'if p.scopes.is_function() {'
mutant export-undeclared section_16_2_1_names_of_a_module parser.rt \
  $'if !p.scopes.declares(name) {' $'if false {'
mutant label-chain labels_of_a_loop_go_through_other_labels statement.rt \
  $'at = p.labels[i].start;' $'at = body_start;'
mutant label-block labels_of_a_loop_go_through_other_labels statement.rt \
  $'if p.labels[i].body != at {' $'if false {'

# The tree, and how it is read.
mutant name-place names_without_a_node_have_their_places tree.rt \
  $'name: Name { text: tree.name(raw.b), start: raw.c, end: raw.d },' $'name: Name { text: tree.name(raw.b), start: raw.start, end: raw.end },'
mutant walk-order section_14_statements walk.rt \
  $'        Tag::DoWhile => {\n            add(stack, node.b);\n            add(stack, node.a);' $'        Tag::DoWhile => {\n            add(stack, node.a);\n            add(stack, node.b);'
mutant walk-reverse section_13_2_literals walk.rt \
  $'parts.reverse();' $'{}'
mutant walk-template section_13_2_literals walk.rt \
  $'                add(stack, tree.ast.item(node.b, i).unwrap_or(ast::NOTHING));\n' $''
mutant kind-cooked section_13_2_literals tree.rt \
  $'cooked: if has(ast::TEMPLATE_COOKED) {' $'cooked: if true {'
mutant kind-role section_15_functions tree.rt \
  $'if has(ast::FUNCTION_ARROW) {' $'if false {'
mutant kind-dowhile section_14_statements tree.rt \
  $'Tag::Continue => Kind::Continue(self.label(raw.a)),' $'Tag::Continue => Kind::Break(self.label(raw.a)),'
mutant kind-export section_16_2_modules tree.rt \
  $'name: self.maybe(raw.b), from: self.at(raw.a)' $'name: None, from: self.at(raw.a)'
mutant root-place the_root_has_the_place_of_the_whole_source statement.rt \
  $'ast::node(Tag::Script, 0, source.len(),' $'ast::node(Tag::Script, 0, p.previous_end,'
mutant tokens-again tokens_and_comments expression.rt \
  $'p.tokens.truncate(saved_tokens);' $'{}'
mutant comments-again tokens_and_comments lexer.rt \
  $'if lexer.keeps && is_new {' $'if lexer.keeps {'
mutant surrogates a_source_is_utf_8_unless_surrogates_are_allowed options.rt \
  $'if !self.allow_surrogates {' $'if false {'
mutant depth-lowered the_limit_can_be_lowered_and_not_raised options.rt \
  $'if steps < MAX_DEPTH { steps } else { MAX_DEPTH }' $'steps'
mutant eval-super an_eval_inherits_what_it_is_told options.rt \
  $'super_call: self.super_call,' $'super_call: false,'
mutant function-ends section_20_2_1_1_1_functions_made_at_run_time function.rt \
  $'if !parameters_closed || !is_punct(&p.token, Punct::LeftBrace) || !body_opened {' $'if false {'
mutant line-pair lines_and_columns options.rt \
  $'if is_line_terminator(c) && !is_pair {' $'if is_line_terminator(c) {'
mutant error-place errors_say_what_and_where error.rt \
  $'{text} at byte {}' $'{text} at {}'

# What the tree is held in.
mutant number-halves nodes_are_small_and_hold_what_they_are_given ast.rt \
  $'(node.a % HALF, node.a / HALF)' $'(node.a % HALF, 0)'
mutant number-cut a_number_past_32_bits_refuses_the_source ast.rt \
  $'                self.is_over = true;\n' $''
mutant number-refused a_number_past_32_bits_refuses_the_source parser.rt \
  $'if ast.is_over {' $'if false {'

[ ${#names[@]} -gt 0 ] || { echo "error: no mutant has such a name" >&2; exit 1; }
status=0
(cd "$work" && "$root/tools/bazel.sh" test --keep_going --jobs="${JOBS:-4}" --test_output=errors //...) > "$work/build.log" 2>&1 || status=$?
(cd "$work" && "$root/tools/bazel.sh" shutdown)
log_of() { echo "$work/bazel-testlogs/$1/diamondback_test/test.log"; }

# Without a defect every test has to pass, or a failure would say nothing. Bazel's status is 3 when only tests fail.
[ "$status" = 3 ] || { echo "error: the build ended with $status and not with failed tests: see $work/build.log" >&2; exit 1; }
grep -E '^//unbroken:diamondback_test .*PASSED' "$work/build.log" > /dev/null ||
  { echo "error: the tests do not pass on the code as it is: see $work/build.log" >&2; exit 1; }

missed=0
for i in "${!names[@]}"; do
  name=${names[i]}
  test=${tests[i]}
  if grep -E "$test.*(FAILED|failed)|(FAILED|failed).*$test" "$(log_of "$name")" > /dev/null; then
    echo "found   $name: the test $test fails"
  else
    echo "MISSED  $name: the test $test does not fail: see $(log_of "$name")"
    missed=1
  fi
done
[ $missed = 0 ] || exit 1
echo "every defect was found: ${#names[@]}"
