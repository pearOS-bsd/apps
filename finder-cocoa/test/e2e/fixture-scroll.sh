# fixture-scroll.sh: ~/Documents/scrolltest, 36 items (long names too) so that every view of a 920 x 520 window scrolls (s35); run in the guest: ssh root@vm sh -s < fixture-scroll.sh
D=/Users/alex/Documents/scrolltest
rm -rf $D; mkdir -p $D; cd $D
for i in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23; do echo "file $i" > "File number $i with some text.txt"; done
for i in 1 2 3 4 5 6; do mkdir "Folder $i"; done
for n in "A very long file name that keeps going and going so that it must wrap to several lines.txt" "Report 2026 final final v2.pdf" "data.csv" "notes.md" "photo one.png" "photo two.png" "archive.zip"; do echo x > "$n"; done
chown -R alex $D; ls | wc -l
