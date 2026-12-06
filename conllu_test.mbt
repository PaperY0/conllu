///|
let simple : String = "# sent_id = 1\n# text = I saw the cat\n1\tI\tI\tPRON\tPRP\t_\t2\tnsubj\t_\t_\n2\tsaw\tsee\tVERB\tVBD\tTense=Past\t0\troot\t_\t_\n3\tthe\tthe\tDET\tDT\t_\t4\tdet\t_\t_\n4\tcat\tcat\tNOUN\tNN\tNumber=Sing\t2\tobj\t_\tSpaceAfter=No\n5\t.\t.\tPUNCT\t.\t_\t2\tpunct\t_\t_\n"

///|
let complex : String = "# newdoc id = test\n# sent_id = 1\n1-2\tcan't\t_\t_\t_\t_\t_\t_\t_\t_\n1\tca\tcan\tAUX\tMD\t_\t3\taux\t_\t_\n2\tn't\tnot\tPART\tRB\t_\t3\tadvmod\t_\t_\n3\tgo\tgo\tVERB\tVB\t_\t0\troot\t_\t_\n3.1\tgoes\tgo\tVERB\tVBZ\t_\t_\t_\t3:conj\t_\n\n# sent_id = 2\n1\tHi\tHi\tINTJ\tUH\t_\t0\troot\t_\tSpaceAfter=No\n"

///|
test "parse: word rows and comments" {
  let sentences = @conllu.parse(simple)
  assert_eq(sentences.length(), 1)
  let s = sentences[0]
  assert_eq(s.comments().length(), 2)
  assert_eq(s.word_count(), 5)
  let root = s.word(2).unwrap()
  assert_eq(root.head().unwrap(), 0)
  assert_eq(root.deprel, "root")
  assert_eq(root.form, "saw")
  let cat = s.word(4).unwrap()
  assert_eq(cat.head().unwrap(), 2)
  assert_eq(cat.misc, "SpaceAfter=No")
}

///|
test "token: enhanced DEPS keep empty-node heads" {
  let text : String = "1\twho\twho\tPRON\tWP\t_\t4\tnsubj\t4:nsubj|5.1:ref\t_\n"
  let sentence = @conllu.parse(text)[0]
  let token = sentence.word(1).unwrap()
  let deps = token.enhanced_deps()
  assert_eq(deps.length(), 2)
  assert_eq(deps[0].head(), "4")
  assert_eq(deps[0].rel(), "nsubj")
  // An empty-node head stays `5.1`, it is not folded into the word index 5.
  assert_eq(deps[1].head(), "5.1")
  assert_eq(deps[1].rel(), "ref")
  assert_eq(deps[1].to_string(), "5.1:ref")
}

///|
test "token: DEPS `_` has no enhanced dependencies" {
  let sentence = @conllu.parse("1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n")[0]
  let token = sentence.word(1).unwrap()
  assert_eq(token.enhanced_deps().length(), 0)
}

///|
test "parse: multiword rows and empty nodes" {
  let sentences = @conllu.parse(complex)
  assert_eq(sentences.length(), 2)
  let s = sentences[0]
  assert_eq(s.word_count(), 3)
  let mut multiwords = 0
  let mut empties = 0
  for row in s.rows() {
    if row.is_multiword() {
      multiwords = multiwords + 1
    }
    if row.is_empty_node() {
      empties = empties + 1
    }
  }
  assert_eq(multiwords, 1)
  assert_eq(empties, 1)
  assert_eq(s.word(1).unwrap().form, "ca")
}

///|
test "serialize: round-trip is byte-identical" {
  let sentences = @conllu.parse(complex)
  let text = @conllu.to_string(sentences)
  assert_eq(text, complex + "\n")
}

///|
test "parse: CRLF input" {
  let crlf = "1\tI\tI\tPRON\tPRP\t_\t0\troot\t_\t_\r\n"
  let sentences = @conllu.parse(crlf)
  assert_eq(sentences.length(), 1)
  assert_eq(sentences[0].word_count(), 1)
  assert_eq(sentences[0].word(1).unwrap().misc, "_")
}

///|
test "validate: clean sentence has no errors" {
  let sentences = @conllu.parse(simple)
  let diagnostics = @conllu.validate(sentences)
  assert_eq(@conllu.count_errors(diagnostics), 0)
}

///|
test "validate: broken ids and root count are reported" {
  let broken : String = "1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n1\tb\tb\tNOUN\tNN\t_\t1\tdep\t_\t_\n2\tc\tc\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let sentences = @conllu.parse(broken)
  let diagnostics = @conllu.validate(sentences)
  let codes : Array[String] = []
  for d in diagnostics {
    codes.push(d.code)
  }
  assert_true(codes.contains("ID_SEQUENCE"))
  assert_true(codes.contains("ROOT_COUNT"))
}

///|
test "validate: self loop detected" {
  let broken : String = "1\ta\ta\tNOUN\tNN\t_\t1\troot\t_\t_\n"
  let sentences = @conllu.parse(broken)
  let diagnostics = @conllu.validate(sentences)
  assert_true(@conllu.count_errors(diagnostics) > 0)
}

///|
test "evaluate: identical parses score 100" {
  let gold = @conllu.parse(simple)
  let pred = @conllu.parse(simple)
  let result = @conllu.evaluate(gold, pred)
  assert_eq(result.aligned_tokens, 5)
  assert_eq(result.uas_correct, 5)
  assert_eq(result.las_correct, 5)
  assert_eq(result.uas(), 100.0)
  assert_eq(result.las(), 100.0)
}

///|
test "evaluate: one wrong head lowers both scores" {
  let wrong : String = "# sent_id = 1\n# text = I saw the cat\n1\tI\tI\tPRON\tPRP\t_\t2\tnsubj\t_\t_\n2\tsaw\tsee\tVERB\tVBD\tTense=Past\t0\troot\t_\t_\n3\tthe\tthe\tDET\tDT\t_\t4\tdet\t_\t_\n4\tcat\tcat\tNOUN\tNN\tNumber=Sing\t1\tobj\t_\tSpaceAfter=No\n5\t.\t.\tPUNCT\t.\t_\t2\tpunct\t_\t_\n"
  let gold = @conllu.parse(simple)
  let pred = @conllu.parse(wrong)
  let result = @conllu.evaluate(gold, pred)
  assert_eq(result.aligned_tokens, 5)
  assert_eq(result.uas_correct, 4)
  assert_eq(result.las_correct, 4)
}

///|
test "tree: children, depth and projectivity" {
  let sentences = @conllu.parse(simple)
  let s = sentences[0]
  assert_eq(@conllu.children(s, 2).length(), 3)
  assert_eq(@conllu.depth(s, 2), 1)
  assert_eq(@conllu.depth(s, 4), 2)
  assert_true(@conllu.is_projective(s))
  let crossing : String = "1\ta\ta\tNOUN\tNN\t_\t3\tdep\t_\t_\n2\tb\tb\tNOUN\tNN\t_\t4\tdep\t_\t_\n3\tc\tc\tNOUN\tNN\t_\t0\troot\t_\t_\n4\td\td\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let cs = @conllu.parse(crossing)
  assert_false(@conllu.is_projective(cs[0]))
}

///|
test "eval: uuas tolerates a reversed direction" {
  let gold : String = "1\ta\ta\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n"
  let pred : String = "1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n2\tb\tb\tVERB\tVB\t_\t1\tnsubj\t_\t_\n"
  let g = @conllu.parse(gold)
  let p = @conllu.parse(pred)
  let result = @conllu.evaluate(g, p)
  assert_eq(result.uas(), 0.0)
  assert_eq(result.las(), 0.0)
  assert_eq(result.uuas(), 50.0)
}

///|
test "eval: label-wise accuracy ranks the worst relation first" {
  let gold : String = "1\ta\ta\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n3\tc\tc\tNOUN\tNN\t_\t2\tobj\t_\t_\n"
  let pred : String = "1\ta\ta\tNOUN\tNN\t_\t2\tobj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n3\tc\tc\tNOUN\tNN\t_\t2\tobj\t_\t_\n"
  let g = @conllu.parse(gold)
  let p = @conllu.parse(pred)
  let scores = @conllu.evaluate_by_label(g, p)
  assert_eq(scores.length(), 3)
  assert_eq(scores[0].label, "nsubj")
  assert_eq(scores[0].gold, 1)
  assert_eq(scores[0].correct, 0)
  assert_eq(scores[0].las(), 0.0)
  assert_eq(scores[1].label, "obj")
  assert_eq(scores[1].las(), 100.0)
  assert_eq(scores[2].label, "root")
}

///|
test "tree: path upwards and single-rooted check" {
  let sentences = @conllu.parse(simple)
  let s = sentences[0]
  assert_true(@conllu.is_single_rooted(s))
  let p = @conllu.path(s, 3, 2).unwrap()
  assert_eq(p, [3, 4, 2])
  let to_root = @conllu.path(s, 5, 0).unwrap()
  assert_eq(to_root, [5, 2, 0])
  assert_true(@conllu.path(s, 1, 3) is None)
  // Two roots: the crossing fixture is not single-rooted.
  let crossing : String = "1\ta\ta\tNOUN\tNN\t_\t3\tdep\t_\t_\n2\tb\tb\tNOUN\tNN\t_\t4\tdep\t_\t_\n3\tc\tc\tNOUN\tNN\t_\t0\troot\t_\t_\n4\td\td\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let cs = @conllu.parse(crossing)
  assert_false(@conllu.is_single_rooted(cs[0]))
}

///|
test "group: newdoc and newpar split the file" {
  let text : String = "# newdoc id = d1\n# newpar id = p1\n# sent_id = s1\n1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n\n" +
    "# sent_id = s2\n1\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n\n" +
    "# newpar id = p2\n# sent_id = s3\n1\tc\tc\tNOUN\tNN\t_\t0\troot\t_\t_\n\n" +
    "# newdoc id = d2\n# sent_id = s4\n1\td\td\tNOUN\tNN\t_\t0\troot\t_\t_\n\n" +
    "# sent_id = s5\n1\te\te\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let docs = @conllu.documents(@conllu.parse(text))
  assert_eq(docs.length(), 2)
  assert_eq(docs[0].id(), "d1")
  assert_eq(docs[0].sentence_count(), 3)
  assert_eq(docs[0].paragraph_count(), 2)
  assert_eq(docs[0].paragraphs()[0].id(), "p1")
  assert_eq(docs[0].paragraphs()[0].sentence_count(), 2)
  assert_eq(docs[0].paragraphs()[1].id(), "p2")
  assert_eq(docs[0].paragraphs()[1].sentence_count(), 1)
  assert_eq(docs[1].id(), "d2")
  assert_eq(docs[1].paragraph_count(), 1)
  assert_eq(docs[1].sentence_count(), 2)
  // The grouping lives in ordinary comments, so writing a document back keeps
  // the newdoc/newpar lines in place.
  let rendered = docs[0].to_string()
  assert_true(rendered.contains("# newdoc id = d1"))
  assert_true(rendered.contains("# newpar id = p2"))
}

///|
test "group: a file without newdoc is one anonymous document" {
  let docs = @conllu.documents(@conllu.parse(simple))
  assert_eq(docs.length(), 1)
  assert_eq(docs[0].id(), "")
  assert_eq(docs[0].paragraph_count(), 1)
  assert_eq(docs[0].paragraphs()[0].sentence_count(), 1)
  assert_eq(docs[0].sentences().length(), 1)
}

///|
test "coverage: tags, trees and sentence shapes" {
  let cov = @conllu.coverage(@conllu.parse(complex))
  assert_eq(cov.sentences, 2)
  assert_eq(cov.words, 4)
  assert_eq(cov.upos_used.length(), 4)
  assert_eq(cov.upos_missing.length(), 13)
  assert_eq(cov.deprel_used.length(), 3)
  assert_eq(cov.unknown_upos.length(), 0)
  assert_eq(cov.unknown_deprel.length(), 0)
  assert_eq(cov.projectivity(), 100.0)
  assert_eq(cov.single_rooted, 2)
  assert_eq(cov.multiword_tokens, 1)
  assert_eq(cov.empty_nodes, 1)
  assert_eq(cov.documents, 1)
  assert_eq(cov.paragraphs, 1)
  assert_eq(cov.long_sentences, 0)
  assert_false(cov.full_upos())
}

///|
test "coverage: labels outside the UD spec are reported" {
  let bad : String = "1\ta\ta\tFOO\tX\t_\t0\tweirdrel\t_\t_\n2\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let cov = @conllu.coverage(@conllu.parse(bad))
  assert_eq(cov.unknown_upos.length(), 1)
  assert_eq(cov.unknown_upos[0], "FOO")
  assert_eq(cov.unknown_deprel.length(), 1)
  assert_eq(cov.unknown_deprel[0], "weirdrel")
  assert_eq(cov.multi_rooted, 1)
  assert_eq(cov.single_rooted, 0)
  assert_eq(cov.untagged, 0)
  assert_false(cov.full_deprel())
}

///|
test "eval: documents are scored one by one, worst first" {
  let gold : String = "# newdoc id = d1\n1\ta\ta\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n\n" +
    "# newdoc id = d2\n1\tc\tc\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\td\td\tVERB\tVB\t_\t0\troot\t_\t_\n"
  let pred : String = "# newdoc id = d1\n1\ta\ta\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n\n" +
    "# newdoc id = d2\n1\tc\tc\tNOUN\tNN\t_\t0\troot\t_\t_\n2\td\td\tVERB\tVB\t_\t1\tnsubj\t_\t_\n"
  let scores = @conllu.evaluate_by_document(
    @conllu.parse(gold),
    @conllu.parse(pred),
  )
  assert_eq(scores.length(), 2)
  // d2 lost every edge, so it ranks first; d1 is intact.
  assert_eq(scores[0].id(), "d2")
  assert_eq(scores[0].las(), 0.0)
  assert_eq(scores[0].sentences(), 1)
  assert_eq(scores[0].tokens(), 2)
  assert_eq(scores[1].id(), "d1")
  assert_eq(scores[1].las(), 100.0)
}

///|
test "eval: a prediction missing a document is counted as skipped" {
  let gold : String = "# newdoc id = d1\n1\ta\ta\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n\n# newdoc id = d2\n1\tc\tc\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\td\td\tVERB\tVB\t_\t0\troot\t_\t_\n"
  let pred : String = "# newdoc id = d1\n1\ta\ta\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n"
  let scores = @conllu.evaluate_by_document(
    @conllu.parse(gold),
    @conllu.parse(pred),
  )
  assert_eq(scores.length(), 2)
  assert_eq(scores[1].id(), "d1")
  assert_eq(scores[1].las(), 100.0)
  // d2 has no predicted sentence, so nothing was aligned and both words are skipped.
  assert_eq(scores[0].tokens(), 0)
}

///|
test "coverage: merging files unions the labels and weights the depth" {
  let a = @conllu.coverage(@conllu.parse(simple))
  let b = @conllu.coverage(@conllu.parse(complex))
  let merged = @conllu.merge_coverage([a, b])
  assert_eq(merged.sentences, 3)
  assert_eq(merged.words, 9)
  // 5 tags in `simple` plus 4 in `complex`, with VERB in both: 8 distinct.
  assert_eq(merged.upos_used.length(), 8)
  // Report order is by code point, not by length: a one-letter tag like `X`
  // must not jump to the front just because it is short.
  assert_eq(merged.upos_used[0], "AUX")
  assert_eq(merged.upos_used[merged.upos_used.length() - 1], "VERB")
  assert_eq(merged.unknown_upos.length(), 0)
  assert_eq(merged.multiword_tokens, 1)
  assert_eq(merged.empty_nodes, 1)
  // The average is rebuilt from the token-weighted depth totals, not by
  // averaging the two per-file averages.
  let expected = (a.depth_total + b.depth_total).to_double() / 9.0
  assert_eq(merged.avg_depth, expected)
}

///|
test "validate: document checks catch reused ids across sentences" {
  let text : String = "# newdoc id = d1\n# newpar id = p1\n# sent_id = s1\n1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n\n" +
    "# sent_id = s1\n1\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n\n" +
    "# newdoc id = d1\n# sent_id = s2\n1\tc\tc\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let diagnostics = @conllu.validate_documents(@conllu.parse(text))
  assert_eq(diagnostics.length(), 2)
  assert_eq(@conllu.count_errors(diagnostics), 1)
  // The duplicate sent_id is an error; the reused document id is a warning.
  assert_eq(diagnostics[0].code, "SENT_ID_DUPLICATE")
  assert_eq(diagnostics[1].code, "NEWDOC_ID_DUPLICATE")
}

///|
test "validate: paragraph ids are only unique inside their document" {
  let text : String = "# newdoc id = d1\n# newpar id = p1\n# sent_id = s1\n1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n\n" +
    "# newdoc id = d2\n# newpar id = p1\n# sent_id = s2\n1\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  // Same paragraph id in two different documents is legal: nothing reported.
  assert_eq(@conllu.validate_documents(@conllu.parse(text)).length(), 0)
  let same_doc : String = "# newdoc id = d1\n# newpar id = p1\n# sent_id = s1\n1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n\n" +
    "# newpar id = p1\n# sent_id = s2\n1\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let diagnostics = @conllu.validate_documents(@conllu.parse(same_doc))
  assert_eq(diagnostics.length(), 1)
  assert_eq(diagnostics[0].code, "NEWPAR_ID_DUPLICATE")
}

///|
test "validate: missing sent_id is a warning, not an error" {
  let text : String = "1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let diagnostics = @conllu.validate_documents(@conllu.parse(text))
  assert_eq(diagnostics.length(), 1)
  assert_eq(diagnostics[0].code, "SENT_ID_MISSING")
  assert_eq(@conllu.count_errors(diagnostics), 0)
}

///|
test "stats: counts rows by kind" {
  let sentences = @conllu.parse(complex)
  let st = @conllu.stats(sentences)
  assert_eq(st.sentences, 2)
  assert_eq(st.words, 4)
  assert_eq(st.multiwords, 1)
  assert_eq(st.empty_nodes, 1)
  assert_eq(st.max_length, 3)
}

///|
test "validate: enhanced DEPS accept ref and empty-node heads" {
  // `who` carries an enhanced `ref` relation toward the empty node 5.1,
  // exactly the shape UD treebanks use for relative clauses.
  let enhanced : String = "1\twho\twho\tPRON\tWP\t_\t4\tnsubj\t4:nsubj|5.1:ref\t_\n2\tsaw\tsaw\tVERB\tVBD\t_\t0\troot\t0:root\t_\n3\tthe\tthe\tDET\tDT\t_\t4\tdet\t4:det\t_\n4\tcat\tcat\tNOUN\tNN\t_\t2\tobj\t2:obj\t_\n5\tate\teat\tVERB\tVBD\t_\t4\tacl:relcl\t4:acl:relcl\t_\n5.1\tate\teat\tVERB\tVBD\t_\t_\t_\t2:xcomp\t_\n"
  let sentences = @conllu.parse(enhanced)
  let diagnostics = @conllu.validate(sentences)
  assert_eq(@conllu.count_errors(diagnostics), 0)
}

///|
test "parse: a leading UTF-8 BOM is an encoding artifact, not content" {
  let bom = (0xFEFF).unsafe_to_char().to_string()
  let body : String = "1\tI\tI\tPRON\tPRP\t_\t2\tnsubj\t_\t_\n2\tsaw\tsee\tVERB\tVBD\t_\t0\troot\t_\t_\n"
  let sentences = @conllu.parse(bom + body)
  assert_eq(sentences.length(), 1)
  assert_eq(sentences[0].words()[0].form, "I")
  // canonical output carries no BOM
  assert_eq(@conllu.to_string(sentences), body + "\n")
  // CRLF line endings are accepted too
  let crlf_text : String = "1\tI\tI\tPRON\tPRP\t_\t2\tnsubj\t_\t_\r\n2\tsaw\tsee\tVERB\tVBD\t_\t0\troot\t_\t_\r\n"
  let crlf = @conllu.parse(crlf_text)
  assert_eq(crlf.length(), 1)
  assert_eq(crlf[0].words()[1].misc, "_")
}

///|
test "validate: word-internal spaces are legal (Vietnamese)" {
  // UD guidelines allow "words with spaces"; Vietnamese uses them throughout
  // because spaces delimit syllables, not words. UD_Vietnamese-VTB dev has
  // 5,497 such tokens — rejecting them breaks the whole treebank.
  let vi : String = "# sent_id = vi-1\n# text = Trả lời phỏng vấn\n1\tTrả lời\ttrả lời\tVERB\tV\t_\t0\troot\t_\t_\n2\tphỏng vấn\tphỏng vấn\tVERB\tV\t_\t1\txcomp\t_\t_\n"
  let sentences = @conllu.parse(vi)
  let diagnostics = @conllu.validate(sentences)
  assert_eq(diagnostics.length(), 0)
  // round-trip keeps the spaces untouched
  assert_eq(@conllu.to_string(sentences), vi + "\n")
  // an empty FORM is still an error
  let empty : String = "1\t\t_\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let bad = @conllu.validate(@conllu.parse(empty))
  assert_eq(bad.length(), 1)
  assert_eq(bad[0].code, "FORM_EMPTY")
}

///|
test "json: sentence and document serialization are stable" {
  let sentences = @conllu.parse(
    "# text = hi\n1\thi\thi\tINTJ\tUH\t_\t0\troot\t_\t_\n",
  )
  assert_eq(
    sentences[0].to_json(),
    "{\"line\":1,\"words\":1,\"multiword\":0,\"empty\":0,\"comments\":[\"# text = hi\"],\"tokens\":[{\"kind\":\"word\",\"id\":\"1\",\"form\":\"hi\",\"lemma\":\"hi\",\"upos\":\"INTJ\",\"xpos\":\"UH\",\"feats\":\"_\",\"head\":\"0\",\"deprel\":\"root\",\"deps\":\"_\",\"misc\":\"_\",\"line\":2}]}",
  )
  let document = @conllu.to_json(sentences)
  assert_true(document.has_prefix("{\"sentences\":[{\"line\":1,\"words\":1"))
  assert_eq(
    @conllu.to_json(sentences, source="hi.conllu"),
    "{\"source\":\"hi.conllu\",\"sentences\":[" + sentences[0].to_json() + "]}",
  )
}

///|
test "json: diagnostics serialize as objects with code and severity" {
  let diagnostics = @conllu.validate(
    @conllu.parse(
      "1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n2\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n",
    ),
  )
  assert_eq(diagnostics.length(), 1)
  assert_eq(
    @conllu.diagnostics_to_json(diagnostics),
    "[{\"line\":1,\"severity\":\"error\",\"code\":\"ROOT_COUNT\",\"message\":\"sentence has 2 roots, exactly one is required\"}]",
  )
}
