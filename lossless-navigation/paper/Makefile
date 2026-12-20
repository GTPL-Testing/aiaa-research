# Internal draft: main.pdf.  Shareable version: main-share.pdf (no internal pointers, reader-facing tags).
.PHONY: all draft share student clean
all: draft share
draft:
	latexmk -pdf -interaction=nonstopmode main.tex
share:
	latexmk -pdf -interaction=nonstopmode -jobname=main-share -usepretex='\def\SHAREBUILD{}' main.tex
# AIAA student-conference papers: see ../../aiaa-2027-impossibility and ../../aiaa-2027-algorithm
student:
	cd ../../aiaa-2027-impossibility && latexmk -pdf -interaction=nonstopmode main.tex
	cd ../../aiaa-2027-algorithm && latexmk -pdf -interaction=nonstopmode main.tex
