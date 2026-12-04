"""Rebuild the Project G title and menu foley."""
from pathlib import Path
import subprocess
import sys

if __name__ == "__main__":
    script = Path(__file__).resolve().parents[3] / "scripts/project_sfx.py"
    subprocess.run([sys.executable, str(script), "menu"], check=True)
