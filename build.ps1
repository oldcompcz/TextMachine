$ErrorActionPreference = "Stop"
if (Get-Command py -ErrorAction SilentlyContinue) {
    py tools/build.py
} else {
    python tools/build.py
}
