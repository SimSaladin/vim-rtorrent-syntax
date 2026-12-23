VIM ?= vim

.PHONY: check

# @VADER_OUTPUT_FILE=/dev/stdout

check: .bundle/vader.vim
	cd test && $(VIM) -EsNu vimrc -c "Vader! *.vader"

.bundle/vader.vim:
	git clone --depth 1 https://github.com/junegunn/vader.vim.git .bundle/vader.vim

.bundle/vim-vimhelplint:
	git clone --depth 1 https://github.com/machakann/vim-vimhelplint.git .bundle/vim-vimhelplint
