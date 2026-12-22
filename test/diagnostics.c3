module thrust;
import std::os, std::os::env, std::collections;

const String ERRORS = "test/errors";
const String SELF = "/proc/self/exe";
const String SOURCE_VARIABLE = "THRUST_DIAGNOSE";
const String TARGET_VARIABLE = "THRUST_TARGET";
const String DEFINE_VARIABLE = "THRUST_DEFINES";
const String UNSAFE_VARIABLE = "THRUST_UNSAFE";
// Compiles the source as a file of `tests/`, as `thrust test` does.
const String TESTS_VARIABLE = "THRUST_TESTS";

<*
 Compiler errors terminate the process, so the test binary relaunches itself on the
 source named by SOURCE_VARIABLE and the parent compares what it printed.
*>
fn void diagnose_child() @init
{
	String? source = env::tget_var(SOURCE_VARIABLE);
	if (catch source) return;
	String target_name = env::tget_var(TARGET_VARIABLE) ?? "linux-x64";
	Target* target = find_target(target_name);
	Options options = default_options(target_name);
	options.expansion_limit = 20;
	options.unsafe_arrays = @ok(env::tget_var(UNSAFE_VARIABLE));
	String defines = env::tget_var(DEFINE_VARIABLE) ?? "";
	foreach (define : defines.tsplit(",")) if (define.len) options.defines.push(define);
	if (@ok(env::tget_var(TESTS_VARIABLE)))
	{
		options.tests = canonical_path(source.path_tdirname()!!);
		options.entry = "__tests";
	}
	Program program = parse_file(source, &options, target);
	check_entry(&program, program.entry);
	(void)generate(&program, &options, target);
	print_diagnostics();
	os::exit(0);
}

fn void expect_diagnostic(String name, int code = 1, String target = "linux-x64", bool unsafe = false, bool tests = false)
{
	String source = string::tformat("%s/%s.thrt", ERRORS, name);
	List{String} environment;
	environment.tinit();
	environment.push(string::tformat("%s=%s", SOURCE_VARIABLE, source));
	environment.push(string::tformat("%s=%s", TARGET_VARIABLE, target));
	if (unsafe) environment.push(string::tformat("%s=1", UNSAFE_VARIABLE));
	if (tests) environment.push(string::tformat("%s=1", TESTS_VARIABLE));
	Run run = execute({ SELF }, environment.array_view());
	test::eq(run.code, code);
	expect_err(run, string::tformat("%s/%s.err", ERRORS, name));
}

fn void unknown_word() @test => expect_diagnostic("unknown_word");
fn void macro_expansion_trace() @test => expect_diagnostic("macro_trace");
fn void tests_only_in_the_tests_directory() @test => expect_diagnostic("test_misplaced");
fn void asserts_only_in_tests() @test => expect_diagnostic("assert_misplaced");
fn void asserts_leave_one_bool() @test => expect_diagnostic("assert_result", tests: true);
fn void tests_have_their_own_names() @test => expect_diagnostic("test_twice", tests: true);
fn void expansion_limit() @test => expect_diagnostic("expansion_limit");
fn void intrinsic_argument_types() @test => expect_diagnostic("intrinsic_types");
fn void missing_arguments() @test => expect_diagnostic("missing_arguments");
fn void function_argument_mismatch() @test => expect_diagnostic("call_mismatch");
fn void main_signature() @test => expect_diagnostic("main_signature");
fn void missing_main() @test => expect_diagnostic("missing_main");
fn void unbalanced_loop() @test => expect_diagnostic("loop_stack");
fn void branches_must_join_with_the_same_stack() @test => expect_diagnostic("join_mismatch");
fn void branch_condition() @test => expect_diagnostic("condition_type");
fn void function_result() @test => expect_diagnostic("return_stack");
fn void redefinition() @test => expect_diagnostic("redefinition");
fn void unclosed_block() @test => expect_diagnostic("unclosed_block");
fn void stray_end() @test => expect_diagnostic("stray_end");
fn void stray_go() @test => expect_diagnostic("stray_go");
fn void else_without_if() @test => expect_diagnostic("else_without_if");
fn void failed_assertion() @test => expect_diagnostic("assertion");
fn void unclosed_string() @test => expect_diagnostic("unclosed_string");
fn void invalid_character_literal() @test => expect_diagnostic("bad_character");
fn void missing_include() @test => expect_diagnostic("missing_include");
fn void unknown_type() @test => expect_diagnostic("unknown_type");
fn void empty_struct() @test => expect_diagnostic("empty_struct");
fn void struct_member_lookup() @test => expect_diagnostic("missing_member");
fn void compile_time_division_by_zero() @test => expect_diagnostic("division_by_zero");
fn void compile_time_restrictions() @test => expect_diagnostic("compile_time_call");
fn void nested_functions() @test => expect_diagnostic("nested_function");
fn void let_outside_function() @test => expect_diagnostic("let_outside");
fn void let_duplicate_names() @test => expect_diagnostic("let_duplicate");
fn void let_needs_types() @test => expect_diagnostic("let_untyped");
fn void let_without_enough_values() @test => expect_diagnostic("let_short_stack");
fn void let_struct_without_enough_values() @test => expect_diagnostic("let_struct_short");
fn void structs_are_made_from_their_members() @test => expect_diagnostic("struct_cast");
fn void flatout_needs_a_struct() @test => expect_diagnostic("flatout_value");
fn void structs_are_not_integers() @test => expect_diagnostic("struct_as_integer");
fn void at_needs_an_array_not_a_struct_that_ends_like_one() @test => expect_diagnostic("at_struct");
fn void operators_do_not_reach_into_structs() @test => expect_diagnostic("struct_operands");
fn void binding_names_are_checked() @test => expect_diagnostic("let_conflict");
fn void bindings_end_with_their_block() @test => expect_diagnostic("let_scope");
fn void in_outside_bindings() @test => expect_diagnostic("stray_in");
fn void binding_member_of_a_scalar() @test => expect_diagnostic("binding_not_struct");
fn void unknown_binding_member() @test => expect_diagnostic("binding_member");
fn void istype_rejects_functions() @test => expect_diagnostic("typeis_function");
fn void istype_rejects_macros() @test => expect_diagnostic("typeis_macro");
fn void istype_rejects_intrinsics() @test => expect_diagnostic("typeis_intrinsic");
fn void istype_rejects_unknown_words() @test => expect_diagnostic("typeis_unknown");
fn void istype_needs_a_type() @test => expect_diagnostic("istype_incomplete");
fn void istype_in_a_condition_needs_known_types() @test => expect_diagnostic("istype_in_condition_any");
fn void static_assert_on_a_constant() @test => expect_diagnostic("static_assert_const");
fn void static_assert_on_a_binding() @test => expect_diagnostic("static_assert_binding");
fn void static_assert_sees_inferred_types() @test => expect_diagnostic("static_assert_any");
fn void alias_names_warn() @test => expect_diagnostic("warning_alias", 0);
fn void struct_names_warn() @test => expect_diagnostic("warning_struct", 0);
fn void syscalls_need_linux() @test => expect_diagnostic("non_linux_syscall", 1, "macos-aarch64");
fn void unclosed_conditional() @test => expect_diagnostic("pp_unclosed");
fn void duplicate_else() @test => expect_diagnostic("pp_else_twice");
fn void elif_after_else() @test => expect_diagnostic("pp_elif_after_else");
fn void orphan_end() @test => expect_diagnostic("pp_end_orphan");
fn void orphan_else() @test => expect_diagnostic("pp_else_orphan");
fn void end_in_the_middle_of_a_line_is_a_word() @test => expect_diagnostic("pp_end_midline");
fn void error_directive() @test => expect_diagnostic("pp_error");
fn void warning_directive() @test => expect_diagnostic("pp_warning", 0);
fn void condition_must_be_a_bool() @test => expect_diagnostic("pp_condition_type");
fn void condition_cannot_mix_strings_and_ints() @test => expect_diagnostic("pp_condition_string");
fn void ifdef_takes_one_name() @test => expect_diagnostic("pp_ifdef_extra");
fn void condition_is_required() @test => expect_diagnostic("pp_missing_expression");
fn void unknown_pragmas_warn() @test => expect_diagnostic("pp_unknown_pragma", 0);
fn void pragma_arguments_are_checked() @test => expect_diagnostic("pp_pragma_argument");
fn void inline_pragmas_conflict() @test => expect_diagnostic("pp_pragma_conflict");
fn void export_names_are_checked() @test => expect_diagnostic("pp_pragma_symbol");
fn void useless_pragmas_warn() @test => expect_diagnostic("pp_pragma_ignored", 0);
fn void repeated_pragmas_warn() @test => expect_diagnostic("pp_pragma_repeated", 0);
fn void caller_place_needs_a_place() @test => expect_diagnostic("caller_place_parameter");
fn void caller_place_has_no_address() @test => expect_diagnostic("caller_place_address");
fn void noreturn_functions_cannot_return() @test => expect_diagnostic("noreturn_returns");
fn void va_get_needs_a_type() @test => expect_diagnostic("va_method_form");
fn void va_len_takes_no_type() @test => expect_diagnostic("va_method_type");
fn void va_methods_are_built_in() @test => expect_diagnostic("va_method_builtin");
fn void va_rebind_knows_its_targets() @test => expect_diagnostic("va_rebind_target", target: "macos-aarch64");
fn void va_rebind_needs_the_crt() @test => expect_diagnostic("va_rebind_library", target: "elf-x64");
fn void model_claims_are_checked() @test => expect_diagnostic("model_claim");
fn void only_models_follow_is() @test => expect_diagnostic("model_not_a_model");
fn void model_claims_are_checked_for_each_instance() @test => expect_diagnostic("model_generic_claim");
fn void model_conversions_need_pointer_receivers() @test => expect_diagnostic("model_conversion");
fn void model_conversions_take_an_address() @test => expect_diagnostic("model_cast_value");
fn void private_methods_satisfy_models_in_their_namespace() @test => expect_diagnostic("model_private_cast");
fn void private_methods_are_not_seen_by_is_outside() @test => expect_diagnostic("model_private_claim");
fn void model_methods_keep_the_built_in_names() @test => expect_diagnostic("model_reserved");
fn void models_list_methods_after_has() @test => expect_diagnostic("model_syntax");
fn void model_methods_have_their_own_names() @test => expect_diagnostic("model_duplicate");
fn void va_as_takes_a_model() @test => expect_diagnostic("model_as_type");
fn void type_parameters_want_their_models() @test => expect_diagnostic("model_bound");
fn void model_values_do_not_know_self() @test => expect_diagnostic("model_self");
fn void model_values_become_their_ancestors() @test => expect_diagnostic("model_ancestor");
fn void inherited_methods_have_their_own_names() @test => expect_diagnostic("model_inherited");
fn void bounds_name_models() @test => expect_diagnostic("model_bound_not_a_model");
fn void bounds_follow_their_parameter() @test => expect_diagnostic("model_bound_syntax");
fn void constant_parameters_have_simple_types() @test => expect_diagnostic("generic_constant_type");
fn void constant_parameters_take_values() @test => expect_diagnostic("generic_constant_type_argument");
fn void constant_arguments_fit_their_type() @test => expect_diagnostic("generic_constant_range");
fn void constant_parameters_want_no_model() @test => expect_diagnostic("generic_constant_bound");
fn void packs_are_the_last_parameter() @test => expect_diagnostic("generic_pack_last");
fn void packs_are_not_types() @test => expect_diagnostic("generic_pack_alone");
fn void countof_counts_a_pack() @test => expect_diagnostic("generic_pack_countof");
fn void each_walks_a_pack() @test => expect_diagnostic("generic_pack_each");
fn void deprecated_symbols_warn_on_use() @test => expect_diagnostic("pp_deprecated", 0);
fn void string_constants_compare() @test => expect_diagnostic("pp_string_failed");
fn void strings_do_not_mix_with_ints() @test => expect_diagnostic("pp_string_mixed");
fn void strings_cannot_be_cast() @test => expect_diagnostic("pp_string_cast");
fn void strings_are_not_sizes() @test => expect_diagnostic("pp_string_size");
fn void includes_have_their_own_conditionals() @test => expect_diagnostic("pp_include_orphan");
fn void unclosed_conditional_in_an_include() @test => expect_diagnostic("pp_include_unclosed");
fn void expansion_limit_pragma() @test => expect_diagnostic("pp_expansion_limit");
fn void errors_after_skipped_lines_keep_their_position() @test => expect_diagnostic("pp_skipped_position");
fn void static_assert_cannot_combine_state_with_any() @test => expect_diagnostic("static_assert_state");
fn void deferred_assertions_name_the_failing_use() @test => expect_diagnostic("static_assert_macro");
fn void deferred_assertions_report_failures_in_combinations() @test => expect_diagnostic("static_assert_combination");

fn void integers_of_equal_width_need_a_cast() @test => expect_diagnostic("sign_mismatch");
fn void pointers_to_different_types_do_not_mix() @test => expect_diagnostic("pointer_mismatch");
fn void bindings_need_values_that_fit() @test => expect_diagnostic("bind_out_of_range");
fn void structs_cannot_contain_themselves() @test => expect_diagnostic("struct_by_value");
fn void structs_cannot_contain_themselves_after_other_members() @test => expect_diagnostic("struct_by_value_later");

fn void nominal_types_do_not_mix_with_their_source() @test => expect_diagnostic("nominal_mix");
fn void nominal_types_are_not_implicitly_converted() @test => expect_diagnostic("nominal_implicit");
fn void nominal_pointers_need_a_cast_to_be_read() @test => expect_diagnostic("nominal_pointer");
fn void str_has_no_runtime_equality_yet() @test => expect_diagnostic("str_runtime_equal");

fn void operators_cannot_redefine_builtin_ones() @test => expect_diagnostic("operator_builtin");
fn void equivalent_operators_are_duplicates() @test => expect_diagnostic("operator_duplicate");
fn void comma_operator_has_a_fixed_form() @test => expect_diagnostic("operator_comma_form");
fn void dot_operator_must_be_strict() @test => expect_diagnostic("operator_dot_strict");
fn void user_operators_are_not_compile_time() @test => expect_diagnostic("operator_compile_time");
fn void comparison_operators_return_bool() @test => expect_diagnostic("operator_comparison");
fn void unary_operators_are_not_strict() @test => expect_diagnostic("operator_unary_strict");
fn void at_operators_take_a_container_and_an_index() @test => expect_diagnostic("operator_at_operands");
fn void at_operators_return_a_value() @test => expect_diagnostic("operator_at_result");
fn void at_operators_leave_the_arrays_alone() @test => expect_diagnostic("operator_at_builtin");
fn void at_operators_need_their_indices() @test => expect_diagnostic("operator_at_index");
fn void generic_operators_do_not_overlap() @test => expect_diagnostic("operator_generic_duplicate");
fn void generic_operators_need_a_generic_operand() @test => expect_diagnostic("operator_generic_bare");
fn void generic_operators_find_all_their_types() @test => expect_diagnostic("operator_generic_undeduced");
fn void generic_operators_want_their_models() @test => expect_diagnostic("operator_generic_bound");
fn void generic_operators_check_their_body_when_used() @test => expect_diagnostic("operator_generic_body");
fn void generic_operators_check_their_result_when_used() @test => expect_diagnostic("operator_generic_result");
fn void generic_at_operators_need_their_indices() @test => expect_diagnostic("operator_generic_at");
fn void generic_operators_close_their_parameters() @test => expect_diagnostic("operator_generic_syntax");
fn void at_operators_are_not_chosen_at_random() @test => expect_diagnostic("operator_at_ambiguous");

fn void accessor_sugar_needs_the_right_pointer() @test => expect_diagnostic("sugar_pointer_type");
fn void accessor_sugar_rejects_unknown_members() @test => expect_diagnostic("sugar_unknown_member");
fn void accessor_sugar_needs_a_struct_for_members() @test => expect_diagnostic("sugar_scalar_member");
fn void accessor_sugar_does_not_follow_pointers_to_pointers() @test => expect_diagnostic("sugar_double_pointer");

fn void floats_have_no_remainder() @test => expect_diagnostic("float_remainder");
fn void floats_have_no_bit_operations() @test => expect_diagnostic("float_bits");
fn void integers_are_not_implicitly_floats() @test => expect_diagnostic("float_implicit_int");
fn void floats_do_not_narrow_when_unknown_or_too_large() @test => expect_diagnostic("float_implicit_narrow");
fn void floats_are_not_implicitly_integers() @test => expect_diagnostic("float_to_int_implicit");
fn void floats_do_not_cast_to_bool() @test => expect_diagnostic("float_cast_bool");

fn void float_assertions_fail_like_the_others() @test => expect_diagnostic("float_assert");

fn void funcall_needs_a_function_pointer() @test => expect_diagnostic("funcall_not_pointer");
fn void funcall_checks_its_arguments() @test => expect_diagnostic("funcall_argument");
fn void addrof_needs_a_known_function() @test => expect_diagnostic("addrof_unknown");
fn void nominal_function_types_are_distinct() @test => expect_diagnostic("fn_nominal");
fn void function_pointers_have_no_arithmetic() @test => expect_diagnostic("fn_arithmetic");
fn void function_pointers_are_not_implicitly_pointers() @test => expect_diagnostic("fn_to_ptr");

fn void flag_values_are_powers_of_two() @test => expect_diagnostic("enum_flag_not_power");
fn void flags_have_no_zero() @test => expect_diagnostic("enum_flag_zero");
fn void enumerator_values_must_fit() @test => expect_diagnostic("enum_range");
fn void enumerators_can_run_out_of_values() @test => expect_diagnostic("enum_exhausted");
fn void enums_have_no_arithmetic() @test => expect_diagnostic("enum_arithmetic");
fn void enums_made_by_type_are_distinct() @test => expect_diagnostic("enum_other_type");
fn void enums_are_made_of_integers() @test => expect_diagnostic("enum_underlying");
fn void enumerators_must_exist() @test => expect_diagnostic("enum_unknown_member");
fn void flags_have_no_multiplication() @test => expect_diagnostic("enum_flag_remainder");
fn void signed_flags_are_unsigned() @test => expect_diagnostic("warning_enum_signed", 0);
fn void bindings_hide_names_with_a_warning() @test => expect_diagnostic("warning_hidden_name", 0);
fn void unused_functions_warn() @test => expect_diagnostic("unused_function", 0);
fn void keep_names_a_function() @test => expect_diagnostic("keep_not_function");
fn void keep_names_a_known_function() @test => expect_diagnostic("keep_unknown");
fn void the_standard_library_hides_names_without_warning() @test => expect_diagnostic("hidden_by_library", 0);

fn void constant_indices_are_checked() @test => expect_diagnostic("array_index_constant");
fn void negative_indices_are_out_of_bounds() @test => expect_diagnostic("array_negative_index");
fn void unsafe_arrays_only_warn() @test => expect_diagnostic("warning_unsafe_index", 0, "linux-x64", true);
fn void range_bounds_are_checked() @test => expect_diagnostic("array_range_bounds");
fn void ranges_need_a_known_length() @test => expect_diagnostic("array_range_slice");
fn void views_have_no_step() @test => expect_diagnostic("array_view_step");
fn void ranges_have_a_step() @test => expect_diagnostic("array_range_zero_step");
fn void array_members_are_limited() @test => expect_diagnostic("array_member_size");
fn void arrays_are_not_empty() @test => expect_diagnostic("array_zero_size");
fn void arrays_only_have_a_length_and_data() @test => expect_diagnostic("array_elements");
fn void array_items_are_inside_the_array() @test => expect_diagnostic("array_item_bounds");
fn void array_lengths_are_not_written() @test => expect_diagnostic("array_length_write");
fn void unsafe_array_items_only_warn() @test => expect_diagnostic("array_item_unsafe", 0, "linux-x64", true);
fn void memory_is_not_known_while_compiling() @test => expect_diagnostic("compile_time_memory");
fn void unions_take_one_of_their_members() @test => expect_diagnostic("union_mismatch");
fn void unions_reject_ambiguous_values() @test => expect_diagnostic("union_ambiguous");
fn void unions_are_not_empty() @test => expect_diagnostic("union_empty");

fn void errors_in_several_functions_are_all_reported() @test => expect_diagnostic("recover_functions");
fn void definitions_after_an_error_are_still_read() @test => expect_diagnostic("recover_definitions");
fn void calls_to_a_function_that_failed_are_not_errors() @test => expect_diagnostic("recover_calls");
fn void errors_in_an_include_do_not_stop_the_file() @test => expect_diagnostic("recover_include");
fn void the_compilation_stops_at_the_error_limit() @test => expect_diagnostic("error_limit");
fn void unknown_names_get_a_suggestion() @test => expect_diagnostic("suggestions");
fn void functions_warn_about_the_pragmas_they_ignore() @test => expect_diagnostic("pp_pragma_fn_pack", 0);

fn void edit_distance_counts_single_changes() @test
{
	test::eq(edit_distance("", "abc"), 3);
	test::eq(edit_distance("lenght", "length"), 1);
	test::eq(edit_distance("lenght", "height"), 2);
	test::eq(edit_distance("kitten", "sitting"), 3);
	test::eq(edit_distance("same", "same"), 0);
}

fn void the_closest_name_is_suggested() @test
{
	test::eq(closest("lenght", { "width", "length", "height" })!!, "length");
	test::eq(closest("ab", { "abc", "abd" })!!, "abc");
	test::@check(!@ok(closest("x", { "y", "zz" })), "a one letter word gets no suggestion");
	test::@check(!@ok(closest("count", { "count" })), "the word itself is not a suggestion");
}
fn void generic_functions_need_their_types() @test => expect_diagnostic("generic_without_types");
fn void errors_in_an_instance_show_where_it_comes_from() @test => expect_diagnostic("generic_instance");
fn void instantiation_is_limited() @test => expect_diagnostic("generic_limit");
fn void type_parameters_are_distinct() @test => expect_diagnostic("generic_parameters");
fn void generic_structs_need_their_types() @test => expect_diagnostic("generic_type_without_types");
fn void generic_structs_cannot_contain_themselves() @test => expect_diagnostic("generic_recursive_struct");
fn void private_names_stay_in_their_namespace() @test => expect_diagnostic("namespace_private");
fn void names_of_two_used_namespaces_are_ambiguous() @test => expect_diagnostic("namespace_ambiguous");
fn void namespaces_are_closed_in_their_file() @test => expect_diagnostic("namespace_unclosed");
fn void recovery_closes_the_namespace() @test => expect_diagnostic("namespace_recovery");
fn void deferred_code_leaves_the_stack_empty() @test => expect_diagnostic("defer_stack");
fn void deferred_code_starts_from_an_empty_stack() @test => expect_diagnostic("defer_underflow");
fn void deferred_code_cannot_return() @test => expect_diagnostic("defer_ret");
fn void receivers_are_not_converted() @test => expect_diagnostic("method_receiver_kind");
fn void unknown_methods_are_suggested() @test => expect_diagnostic("method_unknown");
fn void methods_end_with_their_receiver() @test => expect_diagnostic("method_without_receiver");
fn void methods_of_generic_types_are_checked_for_each_instance() @test => expect_diagnostic("method_generic_instance");
fn void try_and_unwrap_take_an_option_or_a_result() @test => expect_diagnostic("option_not_wrapped");
fn void try_returns_the_same_kind_of_failure() @test => expect_diagnostic("option_try_result");
fn void try_and_unwrap_belong_to_functions() @test => expect_diagnostic("option_misplaced");
fn void method_declarations_are_checked() @test => expect_diagnostic("method_declarations");
fn void private_methods_stay_in_their_namespace() @test => expect_diagnostic("method_private");
fn void unknown_methods_of_generic_types() @test => expect_diagnostic("method_generic_unknown");
fn void pragmas_of_the_start_and_the_exit() @test => expect_diagnostic("hooks");
fn void inline_assembly_is_checked() @test => expect_diagnostic("asm");
