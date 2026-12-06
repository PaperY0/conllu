# PaperY0/conllu

[![CI](https://github.com/PaperY0/conllu/actions/workflows/ci.yml/badge.svg)](https://github.com/PaperY0/conllu/actions/workflows/ci.yml)
[![mooncakes](https://img.shields.io/badge/mooncakes-PaperY0%2Fconllu-blue)](https://mooncakes.io/docs/#/PaperY0/conllu/)
[![license](https://img.shields.io/badge/license-Apache--2.0-green)](LICENSE)

MoonBit 里的 **CoNLL-U / Universal Dependencies** 工具链：无损解析与序列化、规范校验、依存树查询、文档/段落分组、语料覆盖分析、UAS/LAS 评测、语料统计，外加一个可直接跑的 CLI（含 gzip 读与写）。

CoNLL-U 是 UD 树库（Universal Dependencies 项目，200+ 语言树库）的唯一交换格式：每句 10 列制表符分隔，句子之间空行分隔，`#` 开头是注释，ID 可以是 `12`（普通词）、`5-6`（多词 token）、`5.1`（空节点）。生态里做分词、词性的包已经不少，但**句法层**（HEAD/DEPREL 树、投射性、UAS/LAS）此前是空白，这个包补的就是这一层。

[English README](README.en.md)

## 架构

一条主干：文本解析成 `Array[Sentence]` 之后，所有分析都是纯函数，CLI 只是这些函数的一层壳。

```
 .conllu / .conllu.gz
        |
        v
   parse(text)  ── 词法错误抛 ConlluError(line, message)
        |
        v
 Array[Sentence]                     Token = 原始 10 列 + RowKind + 行号
        |
        +-- validate() --------------> Array[Diagnostic]（17 UPOS / 37 DEPREL / 树形）
        +-- validate_documents() ----> 跨句 id 唯一性（sent_id / newdoc / newpar）
        +-- tree.mbt ----------------> children / descendants / depth / path /
        |                              is_projective / roots / is_single_rooted
        +-- documents() -------------> Document → Paragraph → Sentence
        +-- stats() -----------------> Stats（句数 / 词数 / 多词 / 空节点 / 树库）
        +-- coverage() --------------> Coverage（标签命中 / 投射性 / 树深 / 长句）
        |       merge_coverage() 合并多文件，TOTAL 行不是"平均的平均"
        |
        +-- evaluate(gold, pred) ----> EvalResult（UAS / UUAS / LAS）
        +-- evaluate_by_label() -----> 按关系拆开的 LAS
        +-- evaluate_by_document() --> 按文档拆分的 UAS / LAS
        |
        v
  to_string() / to_json()  序列化回 CoNLL-U 文本或 JSON（同一套数据，两种出口）
        |
        v
   cmd/main（CLI）
   stats / validate / eval / labels / docs / analyze / dump / roundtrip / compress
   输出：对齐表格 | JSON | TSV | CSV | .conllu.gz（写回后读回自检）

 测试三层：conllu_test.mbt（39 用例）→ tools/golden_test.py（CLI stdout 钉死）
          → tools/diff_test.py（与 Python conllu 在 6 个 UD 切分上逐字段对拍）
```

## 特性

- **无损**：原始 10 列全部保留在 `Token` 里，`to_string` 能逐字节还原（含多词 token、空节点、注释），不认识的列不会被"顺手规范化"。
- **严格报错**：`parse` 对列数、ID 形态、HEAD 数字性做硬校验，出错抛 `ConlluError(line, message)`，行号直接给到源文件。
- **规范校验**：17 个 UPOS、37 个 UD v2 依存关系（含增强 `ref`）、ID 连续性、单根、自环、成环、DEPS 语法与范围，都按 CoNLL-U 规范检查。
- **跨句校验**：`validate_documents` 补上句子级检查看不到的东西——缺 `# sent_id`、`sent_id` 重复、`# newdoc id` 重用、同一文档内段落 id 重用。
- **增强依存可读**：`Token::enhanced_deps()` 把 DEPS 拆成 `EnhancedDep(head, rel)`，空节点头保持 `5.1`，不会被折成单词索引 5。
- **评测**：`evaluate(gold, pred)` 给出 UAS / LAS（百分制），按 1-based 词序对齐，长度不等的句子计入 `skipped_sentences` 而不是静默丢掉。
- **树查询**：`children` / `descendants` / `depth` / `is_ancestor` / `is_projective` / `roots` / `path` / `is_single_rooted`。
- **文档分组**：按 `# newdoc` / `# newpar` 还原 `Document → Paragraph → Sentence` 三层结构，没有边界声明的文件仍算一个匿名文档。
- **覆盖分析**：`coverage` 一次遍历统计 UPOS 与 DEPREL 命中率、规范外标签、投射性与树深、长句与空节点，CLI 里可直接当语料门槛用；`merge_coverage` 把 dev/test 合成一张表。
- **按文档评测**：`evaluate_by_document` 按 `# newdoc` 分组算 UAS / LAS，最差的文档排最前；预测漏掉整篇文档时显示为 0 对齐词，不会把分数悄悄摊平。
- **统计**：句数、词数、多词 token、空节点、注释、最长句、平均句长、涉及的树库；`Stats::to_json()` 与 `Coverage::to_json()` 供别的语言直接取数。
- **对拍过**：与 Python `conllu` 参考解析器在 UD_English-EWT、UD_Chinese-GSD、UD_Japanese-GSD、UD_Vietnamese-VTB 的 dev/test 八个切分（8,051 句、146,870 行）上逐字段零差异，见 [DIFF-REPORT.md](DIFF-REPORT.md)。
- **输出有 golden 兜底**：15 个 CLI 调用的完整 stdout 钉在 `tests/golden/`，CI 每次比对，改格式必现形。

## 安装

```bash
moon add PaperY0/conllu
```

工具链要求 `moonc ≥ 0.10.16`（开发环境为 0.10.22，`moon version --all` 可查）。

## 解析与序列化

```mbt check
///|
test {
  let text = "1\tI\tI\tPRON\tPRP\t_\t2\tnsubj\t_\t_\n2\tsaw\tsee\tVERB\tVBD\t_\t0\troot\t_\t_\n3\tthe\tthe\tDET\tDT\t_\t4\tdet\t_\t_\n4\tcat\tcat\tNOUN\tNN\t_\t2\tobj\tSpaceAfter=No\t_\n5\t.\t.\tPUNCT\t.\t_\t2\tpunct\t_\t_\n"
  let sentences = @conllu.parse(text) catch { _ => [] }
  assert_eq(sentences.length(), 1)
  let sentence = sentences[0]
  assert_eq(sentence.word_count(), 5)
  assert_eq(sentence.words()[1].lemma, "see")
  // HEAD 是解析过的整数，可直接用于树操作
  assert_eq(sentence.words()[1].head(), Some(0))
  // 序列化补回规范要求的句末空行
  assert_eq(@conllu.to_string(sentences), text + "\n")
}
```

解析容忍 **UTF-8 BOM 与 CRLF 行尾**：二者是编码产物而非内容，Windows 编辑器会悄悄加上 BOM，留着它会把第一个 ID 变成 `\uFEFF1` 而拒掉整份合法文件（0.5.2 修复）。规范化输出不带 BOM。

`Sentence` 同时保留注释和全部行：`sentence.rows()` 拿到 `Word` / `Multiword` / `Empty` 三类行，`sentence.comment("text")` 直接取 `# text = ...` 的值。

增强依存（DEPS 列）也能直接取结构化结果，空节点引用保持在 `5.1` 这种形态：

```mbt check
///|
test {
  let text = "1\twho\twho\tPRON\tWP\t_\t4\tnsubj\t4:nsubj|5.1:ref\t_\n"
  let sentences = @conllu.parse(text) catch { _ => [] }
  let deps = sentences[0].word(1).unwrap().enhanced_deps()
  assert_eq(deps.length(), 2)
  assert_eq(deps[0].head(), "4")
  assert_eq(deps[1].head(), "5.1")
  assert_eq(deps[1].rel(), "ref")
}
```

## 校验

```mbt check
///|
test {
  let broken = "1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n2\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let sentences = @conllu.parse(broken) catch { _ => [] }
  let diagnostics = @conllu.validate(sentences)
  assert_eq(@conllu.count_errors(diagnostics), 1)
  assert_eq(diagnostics[0].code, "ROOT_COUNT")
}
```

校验规则按 code 分类，方便 CI 里按类型放行或拦截：

| code | 含义 |
| --- | --- |
| `ID_SEQUENCE` | 词 ID 不是从 1 开始连续递增 |
| `MULTIWORD_SPAN` | 多词 token 的 `5-6` 越界 |
| `HEAD_MISSING` / `HEAD_RANGE` / `HEAD_SELF` | HEAD 非数字、越界、指向自己 |
| `ROOT_COUNT` | 根节点不是恰好 1 个 |
| `CYCLE` | 沿 HEAD 走不到根 |
| `DEPS_FORMAT` / `DEPS_RANGE` / `DEPS_DEPREL` / `DEPS_MISSING` | DEPS 语法、范围、关系名、空节点缺关系 |
| `UPOS_UNKNOWN` / `DEPREL_UNKNOWN` | 不在 UD v2 标签集内 |
| `FORM_EMPTY` | FORM 为空 |
| `SENT_ID_MISSING` / `SENT_ID_DUPLICATE` | 缺 `# sent_id`（警告）/ 重复（错误），由 `validate_documents` 报 |
| `NEWDOC_ID_DUPLICATE` / `NEWPAR_ID_DUPLICATE` | 文档 id 重用 / 同一文档内段落 id 重用（警告） |
| `NEWPAR_WITHOUT_DOC` | `# newpar` 出现在任何 `# newdoc` 之前（警告） |

**词内空格是合法的**。UD 指南明确允许 "words with spaces"：越南语用空格分隔音节而非词，`Trả lời`、`phỏng vấn` 都是一个词（UD_Vietnamese-VTB dev 有 5,497 个这样的 token）；法语、捷克语的长数字 `1 000 000` 同理。校验器不把词内空格当错误——0.5.0 及之前版本的 `FORM_SPACE` 检查会把整批通过上游验证的越南语语料拒之门外，0.5.1 已移除该检查并加入越南语回归。

单句层面的错误 `validate` 就能报，但 id 重复这类问题只有把整份文件放在一起看才成立：

```mbt check
///|
test {
  let text = "# newdoc id = d1\n# sent_id = s1\n1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n\n# sent_id = s1\n1\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let sentences = @conllu.parse(text) catch { _ => [] }
  let diagnostics = @conllu.validate_documents(sentences)
  assert_eq(diagnostics.length(), 1)
  assert_eq(diagnostics[0].code, "SENT_ID_DUPLICATE")
  assert_eq(@conllu.count_errors(diagnostics), 1)
}
```

## 文档与段落

树库不是扁平的句子列表：`# newdoc` 与 `# newpar` 行标出每句属于哪个文档、哪一段。`documents()` 把这层关系还原成三层结构，id 直接取自注释；没有边界声明的文件返回一个 id 为空的匿名文档，而不是空数组。

```mbt check
///|
test {
  let text = "# newdoc id = d1\n# newpar id = p1\n# sent_id = 1\n1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n\n# newpar id = p2\n# sent_id = 2\n1\tb\tb\tNOUN\tNN\t_\t0\troot\t_\t_\n"
  let docs = @conllu.documents(@conllu.parse(text) catch { _ => [] })
  assert_eq(docs.length(), 1)
  assert_eq(docs[0].id(), "d1")
  assert_eq(docs[0].paragraph_count(), 2)
  assert_eq(docs[0].paragraphs()[0].id(), "p1")
  assert_eq(docs[0].paragraphs()[1].id(), "p2")
  assert_eq(docs[0].sentence_count(), 2)
}
```

`# newdoc` 一行同时开启新段落，因此文档不会继承上一段的尾巴；分组信息本身就是普通注释，`Document::to_string` 写回时这些行原样保留。

## 语料覆盖分析

句数词数只能说明体量，说明不了质量。`coverage` 一次遍历回答四个问题：规范里的 17 个 UPOS、37 个 DEPREL 各用到了几个；有没有规范外的标签；树有多深、多少句不投射；长句和空节点有多少。

```mbt check
///|
test {
  let text = "1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n2\tb\tb\tUNKNOWN\tNN\t_\t1\tweird\t_\t_\n"
  let cov = @conllu.coverage(@conllu.parse(text) catch { _ => [] })
  assert_eq(cov.upos_used.length(), 1)
  assert_eq(cov.unknown_upos[0], "UNKNOWN")
  assert_eq(cov.unknown_deprel[0], "weird")
  assert_false(cov.full_upos())
  assert_eq(cov.projectivity(), 100.0)
}
```

多文件时用 `merge_coverage` 或直接给 CLI 多个路径：标签取并集、计数相加、缺失标签按规范重算，平均树深按词数加权重算，不会出现"平均的平均"：

```bash
moon run cmd/main -- analyze data/ud/en_ewt-ud-dev.conllu data/ud/zh_gsd-ud-test.conllu
```

```
file                            sentences   words  upos deprel unknown projective  depth
en_ewt-ud-dev.conllu                2001   25148 17/17  36/37       0     98.35%     11
zh_gsd-ud-test.conllu                500   12010 16/17  29/37       0      97.2%     10
TOTAL                               2501   37158 17/17  37/37       0     98.12%     11
```

## 评测 UAS / LAS

```mbt check
///|
test {
  let gold = "1\ta\ta\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n"
  let pred = "1\ta\ta\tNOUN\tNN\t_\t0\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n"
  let g = @conllu.parse(gold) catch { _ => [] }
  let p = @conllu.parse(pred) catch { _ => [] }
  let result = @conllu.evaluate(g, p)
  assert_eq(result.uas(), 50.0)
  assert_eq(result.las(), 50.0)
}
```

整体分数会掩盖"某几篇文档全错"的情况，`evaluate_by_document` 按 gold 的 `# newdoc` 分组分别算分，最差的排最前：

```mbt check
///|
test {
  let gold = "# newdoc id = d1\n1\ta\ta\tNOUN\tNN\t_\t2\tnsubj\t_\t_\n2\tb\tb\tVERB\tVB\t_\t0\troot\t_\t_\n"
  let pred = "# newdoc id = d1\n1\ta\ta\tNOUN\tNN\t_\t0\troot\t_\t_\n2\tb\tb\tVERB\tVB\t_\t1\tnsubj\t_\t_\n"
  let scores = @conllu.evaluate_by_document(
    @conllu.parse(gold) catch {
      _ => []
    },
    @conllu.parse(pred) catch {
      _ => []
    },
  )
  assert_eq(scores.length(), 1)
  assert_eq(scores[0].id(), "d1")
  assert_eq(scores[0].sentences(), 1)
  assert_eq(scores[0].tokens(), 2)
  // 两条边都接反了：UAS 与 LAS 都是 0。
  assert_eq(scores[0].las(), 0.0)
}
```

CLI 里 `eval <gold> <pred> --by-document` 直接打表，末尾附整体 total。

## 命令行

包自带 `cmd/main`，子命令都直接吃文件，纯文本和 `.conllu.gz` 都支持，输出去 `.gz` 时自动压缩：

```bash
moon run cmd/main -- stats      treebank.conllu   # 句数/词数/多词/空节点/最长句/树库
moon run cmd/main -- stats      treebank.conllu --format json
moon run cmd/main -- validate   treebank.conllu   # 诊断列表，有 error 时退出码 1
moon run cmd/main -- validate   treebank.conllu --documents   # 加上跨句 id 检查
moon run cmd/main -- validate   treebank.conllu --format json   # 每条诊断一个对象，退出码不变
moon run cmd/main -- eval       gold.conllu pred.conllu
moon run cmd/main -- eval       gold.conllu pred.conllu --by-document
moon run cmd/main -- labels     gold.conllu pred.conllu   # 按关系拆开的 LAS
moon run cmd/main -- labels     gold.conllu pred.conllu --format csv
moon run cmd/main -- docs       treebank.conllu   # 文档/段落结构与句数
moon run cmd/main -- analyze    treebank.conllu   # 覆盖报告，规范外标签时退出码 1
moon run cmd/main -- analyze    dev.conllu test.conllu   # 多文件表格 + TOTAL
moon run cmd/main -- analyze    dev.conllu test.conllu --format json
moon run cmd/main -- dump       treebank.conllu   # 归一化 dump，用于对拍
moon run cmd/main -- dump       treebank.conllu --format json
moon run cmd/main -- dump       treebank.conllu --format tsv
moon run cmd/main -- roundtrip  treebank.conllu   # 解析再序列化，校验无损
moon run cmd/main -- compress   treebank.conllu out.conllu.gz   # 规范序列化 + gzip 写回
```

`compress` 会把自己写出的文件再读回来比对，写坏了不会静默产出一个"看着像"的文件。UD_English-EWT dev 实测 1,899,904 → 357,823 字节（18.83%）。

`validate --format json` 输出 `{"file": ..., "diagnostics": [...], "errors": N, "warnings": M}`，每条诊断是 `{"line": 7, "severity": "error", "code": "ROOT_COUNT", "message": "..."}`。CI 里想按 `code` 过滤或统计，不用再正则解析文本行；退出码规则与文本模式一致（有 error 就是 1）。

```bash
moon run cmd/main -- validate corpus.conllu --format json | jq -r '.diagnostics[].code' | sort | uniq -c
```

`labels --format csv` 输出 `label,gold,correct,las` 四列，按 RFC 4180 处理引号，可直接喂给表格或 pandas；默认仍是终端对齐表。

`dump` 的格式是稳定的行式契约（`D/S/w/m/e` 前缀），差分脚本就靠它跟别的实现比对：

```
D 2001
S 7 0 0 4
w 1 From ADP 3 case
```

需要结构化输出时用 `--format json`：一份文件一个 JSON 对象，句子带行号、注释、词/多词/空节点计数，token 保留原始 10 列值，方便别的语言写包装器。

要直接进表格就用 `--format tsv`：固定 13 列表头（`sentence / sent_line / kind / id / form / lemma / upos / xpos / feats / head / deprel / deps / misc`），一行一个 token。CoNLL-U 的列本身不允许制表符，所以不用处理引号：

```python
import pandas as pd
df = pd.read_csv("dump.tsv", sep="\t", dtype=str)
df[df.kind == "word"].groupby("deprel").size().sort_values(ascending=False)
```

## 差分对拍

`tools/diff_test.py` 把本包的 `dump` 与 Python `conllu` 的输出逐行逐字段比对，另外检查 `validate` 零 error、`roundtrip` 无损、自评 UAS=LAS=100%。

```bash
python3 tools/fetch_corpus.py   # 下载 UD 官方语料到 data/ud/（语料不随包分发）
python3 tools/diff_test.py --report
```

当前结果（详见 [DIFF-REPORT.md](DIFF-REPORT.md)）：

| 文件 | 句数 | dump 行数 | 字段不一致 |
| --- | --- | --- | --- |
| en_ewt-ud-dev | 2001 | 27513 | 0 |
| en_ewt-ud-test | 2077 | 27528 | 0 |
| zh_gsd-ud-dev | 500 | 13166 | 0 |
| zh_gsd-ud-test | 500 | 12511 | 0 |
| ja_gsd-ud-dev | 507 | 12795 | 0 |
| ja_gsd-ud-test | 543 | 13578 | 0 |
| vi_vtb-ud-dev | 1123 | 27286 | 0 |
| vi_vtb-ud-test | 800 | 12493 | 0 |

对拍过程里发现并修掉的两个真实 bug：`8.1:obj` 这类指向空节点的 DEPS 被当成数字 `81`（越界误报），以及增强 DEPS 里合法的 `ref` 关系被判成未知标签。

**golden 回归**。对拍依赖外部语料，只能证明"数字对"，证明不了"输出长什么样"。`tests/golden/cases.json` 把十五个 CLI 调用（`stats` / `validate` / `dump` 三种格式 / `eval` / `docs` / `analyze` / 跨句校验 / JSON 诊断 / 越南语词内空格）连同各自的期望 stdout 一起钉住，列顺序、标签大小写、JSON 键名、`pad` 宽度一改就会被抓出来：

```bash
python3 tools/golden_test.py            # 比对，15/15 必须全过
python3 tools/golden_test.py --update   # 有意改动输出后重新生成
```

golden 集跟着 `moon test` 一起进 CI：`integration` job 在差分对拍后跑一遍，所以"本地测试绿了但 CLI 文本悄悄变了"这种情况不会再漏。

## API 参考

完整文档注释可用 `moon doc --serve` 在本地预览（默认 `http://127.0.0.1:3000`），发布后也会出现在 mooncakes 的文档页。

**解析与序列化**

| 函数 | 说明 |
| --- | --- |
| `parse(text) -> Array[Sentence] raise ConlluError` | 按空行分句，校验 10 列与 ID 形态，出错带行号 |
| `to_string(sentences) -> String` | 序列化整份文档，每句后补规范空行 |
| `Sentence::to_string()` | 单句序列化 |
| `Sentence::to_json()` | 单句 JSON 对象（计数、注释、逐 token 原始列） |
| `to_json(sentences, source?=...)` | 整份文档 JSON，`{"source": ..., "sentences": [...]}` |
| `Sentence::words()` / `rows()` / `comments()` | 词行 / 全部行 / 注释 |
| `Sentence::word_count()` | 词行数量（不含多词与空节点） |
| `Sentence::word(i) -> Token?` | 按 1-based 词序取词 |
| `Sentence::comment(key)` | 取 `# key = value` 的 value |
| `Sentence::comment_value(key)` | 同上的通用版本，`Some(value)` / `None` |
| `Token::head() -> Int32?` | HEAD 解析为整数，非数字返回 `None` |
| `Token::is_word()` / `is_multiword()` / `is_empty_node()` | 行类型判定 |
| `Token::to_line()` | 还原一行 10 列 |
| `Token::enhanced_deps() -> Array[EnhancedDep]` | DEPS 拆成 `head:rel`，空节点头原样保留 |
| `EnhancedDep::head()` / `rel()` / `to_string()` | 单条增强依存 |

**校验**

| 函数 | 说明 |
| --- | --- |
| `validate(sentences) -> Array[Diagnostic]` | 全文档校验 |
| `validate_sentence(sentence)` | 单句校验 |
| `validate_documents(sentences)` | 跨句 checks：sent_id / newdoc / newpar 的唯一性与缺失 |
| `Diagnostic::to_string()` | `line 7: error [CODE] message` |
| `Diagnostic::to_json()` | 单条诊断的 JSON 对象 |
| `diagnostics_to_json(diagnostics)` | 诊断列表作为 JSON 数组 |
| `count_errors(diagnostics) -> Int32` | 只数 `Error` 级别 |
| `Diagnostic::to_string()` | `line 12: error [ROOT_COUNT] ...` |

**依存树**

| 函数 | 说明 |
| --- | --- |
| `children(s, head)` / `descendants(s, node)` | 直接孩子 / 全部后代 |
| `path(s, from, to) -> Array[Int32]?` | 从 `from` 沿 HEAD 到祖先 `to`（`to = 0` 走到根） |
| `is_ancestor(s, a, b)` | `a` 是否为 `b` 的祖先 |
| `depth(s, i)` / `max_depth(s)` | 深度 / 最大深度 |
| `is_projective(s)` | 是否无交叉弧 |
| `roots(s)` / `is_single_rooted(s)` | 根节点 / 是否单根 |

**文档与段落**

| 函数 | 说明 |
| --- | --- |
| `documents(sentences) -> Array[Document]` | 按 `# newdoc` / `# newpar` 分组 |
| `Document::id()` / `paragraph_count()` / `sentence_count()` | 文档 id 与两级计数 |
| `Document::paragraphs()` / `sentences()` | 段落列表 / 展开成句子列表 |
| `Paragraph::id()` / `sentences()` / `sentence_count()` | 段落 id 与句数 |
| `Sentence::has_newdoc()` / `has_newpar()` | 是否开启新文档 / 新段落 |
| `Sentence::newdoc_id()` / `newpar_id()` | 对应注释的 id 值 |

**覆盖分析**

| 函数 | 说明 |
| --- | --- |
| `coverage(sentences) -> Coverage` | 标签命中、规范外标签、树形与句长统计 |
| `merge_coverage(covs) -> Coverage` | 合并多文件：标签取并集、计数相加、平均树深按词数重算 |
| `Coverage::upos_used()` / `deprel_used()` | 实际出现的标签（字母序） |
| `Coverage::upos_missing()` / `deprel_missing()` | 规范里没出现的标签 |
| `Coverage::projectivity()` | 投射句占比（百分制） |
| `Coverage::full_upos()` / `full_deprel()` | 是否覆盖全部规范标签 |
| `Coverage::to_string()` | 多行报告，`analyze` 直接打印 |
| `Coverage::to_json()` | 同一份数据作为 JSON 对象 |

**评测与统计**

| 函数 | 说明 |
| --- | --- |
| `evaluate(gold, pred) -> EvalResult` | 对齐后计算 UAS / UUAS / LAS |
| `EvalResult::uas()` / `uuas()` / `las()` | 百分制分数；`uuas` 不计方向 |
| `evaluate_by_label(gold, pred)` | 按 gold 关系拆开的 LAS，最差的排最前 |
| `evaluate_by_document(gold, pred)` | 按 `# newdoc` 分组评测，最差的文档排最前 |
| `DocumentScore::id()` / `sentences()` / `tokens()` / `uas()` / `las()` | 单文档分数 |
| `LabelScore::las()` / `to_string()` | 单关系准确率 |
| `stats(sentences) -> Stats` | 句数、词数、多词、空节点、注释、最长句、树库 |
| `Stats::average_length()` / `to_string()` | 平均句长 / 一行摘要 |
| `Stats::to_json()` | 统计结果作为 JSON 对象 |

## 端到端

一条命令把全流程跑给你看（首次运行会自动下载 UD 测试语料，之后九步全过才退出 0）：

```bash
python3 examples/demo.py
# 1/9 stats → 2/9 validate --documents → 3/9 docs → 4/9 analyze（两切分 + TOTAL）
# 5/9 eval → 6/9 labels --format csv → 7/9 dump --format tsv → 8/9 roundtrip
# 9/9 compress（写回后读回自检）
# demo finished: all nine steps exited 0
```

这条 demo 也挂在 CI 的 `integration` job 里，所以"文档里写的流程"和"实际能跑的流程"不会脱节。

下面是一份样例（`examples/sample.conllu`，随仓库提供）把全部子命令走一遍，输出都是真实跑出来的：

```bash
moon run cmd/main -- stats      examples/sample.conllu
# sentences=1 words=5 multiword=0 empty=0 comments=2 max_len=5 avg_len=5 docs=0
# errors=0

moon run cmd/main -- validate   examples/sample.conllu --documents
# diagnostics=0 errors=0 warnings=0

moon run cmd/main -- docs       examples/sample.conllu
# doc    1 id=-                        sentences=    1 paragraphs=1
# documents=1 paragraphs=1

moon run cmd/main -- dump       examples/sample.conllu --format tsv
# sentence	sent_line	kind	id	form	lemma	upos	xpos	feats	head	deprel	deps	misc
# 1	1	word	1	I	I	PRON	PRP	_	2	nsubj	_	_

moon run cmd/main -- compress   examples/sample.conllu /tmp/sample.conllu.gz
# compress: 1 sentences 216 -> 186 bytes (86.11% of input)
# verify: /tmp/sample.conllu.gz reads back identically
```

评测流程则是三步：`stats` / `validate` 确认语料可用，`eval` 出总分，`eval --by-document` 与 `labels` 定位错在哪些文档、哪些关系：

```bash
moon run cmd/main -- eval   gold.conllu pred.conllu
moon run cmd/main -- eval   gold.conllu pred.conllu --by-document
moon run cmd/main -- labels gold.conllu pred.conllu --format csv
```

## 许可与语料

代码 Apache-2.0。UD 树库是 CC BY-SA 4.0，只作为测试夹具下载，不进仓库、不进发布包；引用请遵循 Universal Dependencies 项目的署名要求。第三方组件与许可证明细见 [NOTICE](NOTICE)。

**验收自查**：对照验收标准的逐条证据、一键复现命令与测试覆盖率量化见 [VERIFICATION.md](VERIFICATION.md)。
