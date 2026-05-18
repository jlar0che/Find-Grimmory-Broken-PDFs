# Grimmory PDF Issue Finder

A Bash script to scan a PDF library and identify PDF files potentially corrupted by versions of Grimmory prior to `v3.1.0`.

---

## Background

A bug affecting versions of [Grimmory](https://github.com/grimmory-tools/grimmory) prior to `v3.1.0` could damage certain PDF files when updating their metadata.

In some cases, affected PDFs would:

- Fail to open properly in PDF readers
- Lose page structure information
- Become partially or completely unusable
- Trigger structural warnings/errors when checked with `qpdf`

The issue has since been fixed in Grimmory `v3.1.0`, but users who previously edited PDF metadata may still have damaged files in their libraries.

This tool was created to help these users:

- Recursively scan their PDF collections
- Detect PDFs matching the known Grimmory corruption pattern
- Log affected files to a CSV report
- Identify additional serious PDF structural errors

---

## Features

- Recursively scans all PDFs in a directory and its subdirectories
- Uses `qpdf --check` to analyze PDF structure
- Detects the known Grimmory corruption signature
- Logs damaged PDFs to a CSV file
- Detects other serious PDF structural errors
- Live progress display with:
  - Percentage complete
  - Current file being checked
  - Grimmory issue count
  - Timeout count
- Runtime statistics at completion
- Safe handling of spaces and special characters in filenames

---

## Requirements

- Linux / macOS / WSL
- Bash
- [`qpdf`](https://qpdf.sourceforge.io/)
- `timeout` command (normally included in GNU coreutils)

---

## Installing qpdf

### Ubuntu / Debian

```bash
sudo apt update
sudo apt install qpdf
```

---

## Usage

### Basic usage

Run from the directory containing your PDF library:

```bash
./find-broken-pdfs.sh
```

This will:

- Scan the current directory recursively
- Create:

```text
grimmory_pdf_issues.csv
```

---

### Specify output filename

```bash
./find-broken-pdfs.sh my_results.csv
```

---

### Specify scan directory

```bash
./find-broken-pdfs.sh results.csv /path/to/pdf/library
```

---

### Override timeout

Default timeout per PDF is 180 seconds.

Example:

```bash
QPDF_TIMEOUT_SECONDS=300 ./find-broken-pdfs.sh
```

---

## Example Output

### Terminal Progress

```text
[ 42%] 572/1353 | Grimmory: 17 | Serious other: 2 | Timeouts: 0 | ./Books/Philosophy/example.pdf
```

### Completion Summary

```text
Done.
PDFs scanned: 1353
Grimmory-pattern broken PDFs found: 53
Other serious qpdf errors logged: 4
Timed-out PDF checks logged: 0
Total runtime: 18m 42s
CSV saved to: grimmory_pdf_issues.csv
```

---

## CSV Output Format

The generated CSV file contains:

| Column | Description |
|---|---|
| filename | PDF filename |
| path | Directory containing the PDF |
| issue | Detected issue |

Example:

```csv
"filename","path","issue"
"example.pdf","/books/philosophy","GRIMMORY_PATTERN: catalog /Type invalid or missing; /Pages points to null/non-dictionary object"
```

---

## Grimmory Corruption Pattern Detected

This script detects a Grimmory-specific corruption pattern confirmed from real damaged PDFs, including combinations of warnings such as:

```text
catalog /Type entry missing or invalid
dictionary key /Pages
object of type null
```

These patterns were observed in PDFs damaged by Grimmory metadata updates prior to `v3.1.0`.

---

## Important Notes

- Always maintain backups of your PDF collection! This saved me from the Grimmory PDF corruption bug!
- This tool is designed specifically around the known Grimmory corruption signature.
- The script may also identify unrelated serious PDF structural errors.
- Warning-only `qpdf` messages are intentionally ignored because many PDFs contain harmless structural warnings.

---

## Screenshots

### Running the Tool

<img src="./assets/images/start.png" alt="Screenshot 1" width="100%">

### Results

<img src="./assets/images/results.png" alt="Screenshot 2" width="100%">

---

## Related Links

- Grimmory GitHub Repo:  
  https://github.com/grimmory-tools/grimmory

- Grimmory Discussion About the Bug:  
  https://github.com/orgs/grimmory-tools/discussions/1060

- qpdf:  
  https://qpdf.sourceforge.io/

---

## License

GPL3

---

## Acknowledgements

Thanks to the Grimmory maintainers and community members who helped identify and diagnose the PDF corruption issue.
