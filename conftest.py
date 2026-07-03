import os
import sys

# Ensure the repo root is importable so `from src.temperature import ...` works
# regardless of where pytest is invoked from.
sys.path.insert(0, os.path.dirname(__file__))
