echo "For arch devx: gcc permissive wrapper"
D=./sandbox3/devx/usr/bin
if [ -f $D/gcc ] && [ ! -e $D/gcc-real ]; then
	mv -f $D/gcc $D/gcc-real
fi
cp -vf ./support/gcc14_permissive/gcc $D/gcc
chmod +x $D/gcc
ln -svf gcc $D/cc
