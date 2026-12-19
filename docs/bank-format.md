# Question bank format (version 2)

A question bank is one JSON file per course or certification. Every `.json`
file in `assets/banks/` is imported when the app starts. Name the file after
its course id, e.g. `assets/banks/isc2-cc.json`.

## Example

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

## Fields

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
| `questions[].options` | yes | 2–8 options, exactly one with `"correct": true`. |
| `options[].id` | yes | Lowercase letters or digits (`a`, `b`, …); unique within the question. |
| `options[].text` | yes | Non-empty text. |
| `options[].correct` | yes | `true` or `false`. |
| `options[].explanation` | no | Why this option is right or wrong. |

Unknown keys are errors, so a misspelt key cannot silently drop content. The
app reports every problem with its JSON path, for example
`$.topics[0].questions[3].options: expected exactly 1 correct option, found 2`.
`flutter test` also checks every bundled bank.

## Ids and updates

Bookmarks and answer history refer to questions by id. When a bank file
changes, the app re-imports it on next launch (it compares SHA-256 hashes) and:

- updates questions whose id still exists, keeping their history;
- adds new questions;
- deletes questions, options and topics the file no longer contains.

So: fix typos freely, but never give an existing id to a different question.
To replace a question, give the new one a new id.

## Content policy

Course banks are generic concept practice. They must not contain, or be
derived from, assignment, project, quiz or exam solutions of any course.
