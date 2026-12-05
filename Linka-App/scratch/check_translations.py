
import re
from collections import Counter

def find_duplicates(file_path):
    with open(file_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # Split by language sections
    sections = re.split(r'AppLanguage\.(\w+): \{', content)
    
    # sections[0] is everything before first language
    # then sections[1] is name, sections[2] is content, and so on
    for i in range(1, len(sections), 2):
        lang = sections[i]
        lang_content = sections[i+1]
        
        # Extract keys: 'key': 'value'
        keys = re.findall(r"^\s*'(\w+)'\s*:", lang_content, re.MULTILINE)
        
        counts = Counter(keys)
        for key, count in counts.items():
            if count > 1:
                print(f"Duplicate key '{key}' in language '{lang}' ({count} times)")

if __name__ == "__main__":
    find_duplicates(r'e:\Project\Linka\Linka-App\lib\core\localization\app_translations.dart')
