; extends

; nvim-treesitter's upstream query only captures "and" and "or". Match the
; grammar nodes so every IEEE gate and switch primitive is covered together.
[
  (cmos_switchtype)
  (enable_gatetype)
  (mos_switchtype)
  (n_input_gatetype)
  (n_output_gatetype)
  (pass_en_switchtype)
  (pass_switchtype)
  "pulldown"
  "pullup"
] @keyword.operator

; Textual operators used by constraints and concurrent assertions.
[
  "accept_on"
  "before"
  "dist"
  "eventually"
  "first_match"
  "implies"
  "intersect"
  "matches"
  "nexttime"
  "reject_on"
  "restrict"
  "s_always"
  "s_eventually"
  "s_nexttime"
  "s_until"
  "s_until_with"
  "sync_accept_on"
  "sync_reject_on"
  "throughout"
  "until"
  "until_with"
  "with"
  "within"
] @keyword.operator

; Keyword families omitted by the upstream query.
[
  "binsof"
  "deassign"
  "design"
  "edge"
  "endtable"
  "final"
  "forkjoin"
  "ifnone"
  "incdir"
  "instance"
  "let"
  "liblist"
  "library"
  "noshowcancelled"
  "pulsestyle_ondetect"
  "pulsestyle_onevent"
  "randsequence"
  "showcancelled"
  "solve"
  "specparam"
  "table"
  "untyped"
  "use"
  "wildcard"
] @keyword

"randcase" @keyword.conditional

[
  "cell"
  "context"
  "local"
  "packed"
  "protected"
  "scalared"
  "soft"
  "strong"
  "var"
  "vectored"
  "weak"
] @keyword.modifier

"null" @constant.builtin

; Primitive drive/charge strengths are keywords too, but their grammar nodes
; are distinct from the identically-spelled net types.
[
  (strength0)
  (strength1)
  "highz0"
  "highz1"
  "large"
  "medium"
  "small"
] @keyword.modifier

; Cover every operator node/token missing upstream, including compound
; assignments, wildcard equality, exponentiation, and assertion operators.
[
  (assignment_operator)
  (unary_module_path_operator)
  "!="
  "!=="
  "!=?"
  "%"
  "%="
  "&"
  "&&"
  "&&&"
  "&="
  "*"
  "**"
  "*="
  "+"
  "++"
  "+:"
  "+="
  "-"
  "--"
  "-:"
  "-="
  "->"
  "->>"
  "/"
  "/="
  ":/"
  ":="
  "<"
  "<->"
  "<<"
  "<<<"
  "<<<="
  "<<="
  "<="
  "="
  "=="
  "==="
  "==?"
  "=>"
  ">"
  ">="
  ">>"
  ">>="
  ">>>"
  ">>>="
  "^"
  "^="
  "^~"
  "|"
  "|->"
  "|="
  "|=>"
  "||"
  "~"
  "~&"
  "~^"
  "~|"
] @operator

; Complete compiler-directive coverage. Nodes are used where the grammar
; exposes the directive as a named token rather than an anonymous literal.
[
  "`__FILE__"
  "`__LINE__"
  "`begin_keywords"
  "`line"
  "`pragma"
  "`unconnected_drive"
  (celldefine_compiler_directive)
  (endcelldefine_compiler_directive)
  (endkeywords_directive)
  (file_or_line_compiler_directive)
  (resetall_compiler_directive)
  (undefineall_compiler_directive)
] @keyword.directive.define
