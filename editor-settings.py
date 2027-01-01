#!/usr/bin/env python3
# editor-settings.py <file> <ours>: adds to an editor's settings file the keys of <ours> it does not have. Both are JSON that may
# have comments and trailing commas. What the file has stays as it is written: nothing is changed or removed, keys are put in.
import json
import os
import re
import sys

TOKEN = re.compile(r'"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*.*?\*/|[{}\[\]:,]|[^\s{}\[\]:,"/]+|\s+|.', re.S)


def tokens(text):
    found = []
    for match in TOKEN.finditer(text):
        word = match.group()
        if not (word.isspace() or word.startswith("//") or word.startswith("/*")):
            found.append((match.start(), word))
    return found


def word_at(words, at):
    if at >= len(words):
        raise ValueError("it ends too early")
    return words[at][1]


def parse(words, at):
    """A node is (value, where its "{" ends, its members). Returns the node and the next word's number."""
    word = word_at(words, at)
    if word == "{":
        start, members, at = words[at][0] + 1, {}, at + 1
        while word_at(words, at) != "}":
            key = json.loads(word_at(words, at))
            if not isinstance(key, str) or word_at(words, at + 1) != ":":
                raise ValueError("a key is expected")
            members[key], at = parse(words, at + 2)
            if word_at(words, at) == ",":
                at += 1
            elif word_at(words, at) != "}":
                raise ValueError("a comma is missing")
        return ({k: v[0] for k, v in members.items()}, start, members), at + 1
    if word == "[":
        items, at = [], at + 1
        while word_at(words, at) != "]":
            item, at = parse(words, at)
            items.append(item[0])
            if word_at(words, at) == ",":
                at += 1
            elif word_at(words, at) != "]":
                raise ValueError("a comma is missing")
        return (items, None, None), at + 1
    return (json.loads(word), None, None), at + 1


def read(text):
    words = tokens(text)
    node, end = parse(words, 0)
    if end != len(words) or node[2] is None:
        raise ValueError("it is not one object")
    return node


def merge(have, ours, depth, name, edits, kept):
    missing = []
    for key, want in ours[2].items():
        mine = have[2].get(key)
        if mine is None:
            missing.append("\n%s%s: %s" % ("  " * depth, json.dumps(key), json.dumps(want[0])))
        elif mine[2] is not None and want[2] is not None:
            merge(mine, want, depth + 1, name + [key], edits, kept)
        elif mine[0] != want[0]:
            kept.append((" > ".join(name + [key]), json.dumps(want[0])))
    if missing:
        after = "," if have[2] else "\n" + "  " * (depth - 1)
        edits.append((have[1], ",".join(missing) + after))


def main():
    target, ours_path = sys.argv[1:]
    with open(ours_path, encoding="utf-8") as file:
        ours_text = file.read()
    text = ""
    if os.path.exists(target):
        with open(target, encoding="utf-8", newline="") as file:
            text = file.read()
    mark = "\ufeff" if text.startswith("\ufeff") else ""
    text = text[len(mark):]
    if not tokens(text):
        # No file, or one with nothing but comments: ours goes after what is there.
        with open(target, "w", encoding="utf-8", newline="") as file:
            file.write(mark + text + ("\n" if text and not text.endswith("\n") else "") + ours_text)
        return
    edits, kept = [], []
    try:
        merge(read(text), read(ours_text), 1, [], edits, kept)
    except ValueError as error:
        print("Left as it is, it could not be read (%s): %s" % (error, target))
        return
    for name, value in kept:
        print("Kept your %s in %s (a new app would have %s)" % (name, target, value))
    if not edits:
        return
    for where, added in sorted(edits, reverse=True):
        text = text[:where] + added + text[where:]
    with open(target, "w", encoding="utf-8", newline="") as file:
        file.write(mark + text)


main()
