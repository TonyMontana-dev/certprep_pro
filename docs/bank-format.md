# Question bank format (version 2)

A question bank is one file per course or certification, written in JSON or
Markdown. Both formats hold the same data and follow the same rules.

- **Bundled banks**: every `.json` or `.md` file in `assets/banks/` is
  imported when the app starts. Name the file after its course id, e.g.
  `assets/banks/isc2-cc.json`.
- **Your own banks**: in the app, open Settings → Question banks → Import, and
  choose a `.json` or `.md` file (up to 5 MB, UTF-8 text). The app checks the
  file and shows what it contains before importing it.
- **Check a file on a computer**: `dart run tool/validate_bank.dart my-bank.md`
  reports every problem, or a summary when the file is valid.

## JSON

```json
{
  "formatVersion": 2,
  "track": { "id": "certifications", "title": "Certifications" },
  "course": { "id": "isc2-cc", "title": "ISC2 Certified in Cybersecurity (CC)" },
  "topics": [
    {
      "id": "isc2-cc.security-principles",
      "title": "Security Principles",
      "questions": [
        {
          "id": "isc2-cc-0001",
          "stem": "What is the primary goal of information security?",
          "explanation": "The primary goal is to ensure the confidentiality, integrity, and availability of information.",
          "options": [
            { "id": "a", "text": "Maximize system performance", "correct": false },
            { "id": "b", "text": "Ensure the CIA triad", "correct": true,
              "explanation": "Optional: why this option is right." },
            { "id": "c", "text": "Prevent physical access", "correct": false },
            { "id": "d", "text": "Minimize cost of security", "correct": false }
          ]
        }
      ]
    }
  ]
}
```

### Fields

| Field | Required | Rules |
|---|---|---|
| `formatVersion` | yes | Must be `2`. |
| `track.id`, `course.id` | yes | Lowercase letters and digits, joined by `-` or `.`. |
| `track.title`, `course.title` | yes | Non-empty text. One track id must have the same title in every file. |
| `topics` | yes | Non-empty list, in the order the app shows them. |
| `topics[].id` | yes | Starts with `<course id>.`; unique. |
| `topics[].questions` | yes | Non-empty list. |
| `questions[].id` | yes | Starts with `<course id>-`; unique. Never reuse or change it (see below). |
| `questions[].stem` | yes | Non-empty text. |
| `questions[].explanation` | no | Shown after answering and on flashcards. |
| `questions[].draft` | no | `true` marks a question that has not been reviewed yet; the app labels it "Draft". |
| `questions[].options` | yes | 2–8 options, exactly one with `"correct": true`. |
| `options[].id` | yes | Lowercase letters or digits (`a`, `b`, …); unique within the question. |
| `options[].text` | yes | Non-empty text. |
| `options[].correct` | yes | `true` or `false`. |
| `options[].explanation` | no | Why this option is right or wrong. |

Unknown keys are errors, so a misspelt key cannot silently drop content.
Problems are reported with their JSON path, for example
`$.topics[0].questions[3].options: expected exactly 1 correct option, found 2`.

## Markdown

The same bank in Markdown:

```markdown
---
formatVersion: 2
track: certifications
trackTitle: Certifications
course: isc2-cc
courseTitle: ISC2 Certified in Cybersecurity (CC)
---

# ISC2 CC

## Security Principles {#isc2-cc.security-principles}

### isc2-cc-0001
What is the primary goal of information security?

- [ ] Maximize system performance
- [x] Ensure the CIA triad
  Optional: why this option is right.
- [ ] Prevent physical access
- [ ] Minimize cost of security

Explanation: The primary goal is to ensure the confidentiality, integrity,
and availability of information.

### isc2-cc-0002 [draft]
...
```

Rules:

- **Front matter** (required): the file starts with `---`, then exactly the
  keys `formatVersion`, `track`, `trackTitle`, `course` and `courseTitle` as
  `key: value` lines, then `---`. This is a fixed list of keys, not general
  YAML.
- **Title** (optional): one `# ...` line before the first topic. Ignored.
- **Topic**: `## Title {#topic-id}`.
- **Question**: `### question-id`, or `### question-id [draft]` for a draft.
  The lines after it, up to the first option, are the stem.
- **Options**: `- [ ] text` for a wrong option and `- [x] text` for the
  correct one. Option ids are assigned in order: `a`, `b`, `c`, …, so
  reordering options changes their ids.
- **Option explanation** (optional): lines indented by two spaces (or a tab)
  directly under an option.
- **General explanation** (optional): a line starting with `Explanation:`
  after the options; it continues to the next heading.
- Lines of a paragraph are joined with a space; a blank line starts a new
  paragraph. Text is shown as written: Markdown formatting such as `**bold**`
  is not rendered.

Problems are reported with line numbers, for example
`line 42: options: expected exactly 1 correct option, found 2`.

## Ids and updates

Bookmarks and answer history refer to questions by id. When a bank file
changes, it is re-imported (the app compares SHA-256 hashes) and:

- questions whose id still exists are updated and keep their history;
- new questions are added;
- questions, options and topics the file no longer contains are deleted.

So: fix typos freely, but never give an existing id to a different question.
To replace a question, give the new one a new id.

Imported banks cannot use the course id of a bundled bank. If a later version
of the app bundles a course you imported, the bundled version replaces yours.
Removing an imported bank deletes its questions and their bookmarks; your
answer history is kept and reappears if you import the bank again.

## Content policy

Course banks are generic concept practice. They must not contain, or be
derived from, assignment, project, quiz or exam solutions of any course.
Questions written with AI assistance stay marked as drafts until a person
has checked them.
