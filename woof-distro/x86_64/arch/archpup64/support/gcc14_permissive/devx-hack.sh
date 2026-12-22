echo "For arch devx: gcc/g++ compatibility wrappers"
D=./sandbox3/devx/usr/bin
for c in gcc g++; do
	if [ -f $D/$c ] && [ ! -e $D/$c-real ]; then
		mv -f $D/$c $D/$c-real
	fi
	cp -vf ./support/gcc14_permissive/$c $D/$c
	chmod +x $D/$c
done
ln -svf gcc $D/cc
ln -svf g++ $D/c++
