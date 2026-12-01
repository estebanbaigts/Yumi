#!/bin/sh
# Rebuild ../compagnon.html from the head, the numbered screens and the tail.
cd "$(dirname "$0")" && cat head.html [0-9][0-9]-*.html tail.html > ../compagnon.html
