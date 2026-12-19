# vim-weaselwords

[![CI](https://github.com/mo42/vim-weaselwords/actions/workflows/ci.yml/badge.svg)](https://github.com/mo42/vim-weaselwords/actions/workflows/ci.yml)

Improve your writing in Vim and Neovim by highlighting weasel words (red) and
passive voice (blue).

![vim-weaselwords highlighting weasel words and passive voice](example.png)

- Plain word lists that you can extend, trim or write for a new language.
- Works offline. Your text never leaves the editor.
- Follows `'spelllang'`, so it fits into an existing spell checking setup.
- Passive voice detection (experimental) for English and German.
- Optional [E-Prime](https://en.wikipedia.org/wiki/E-Prime) mode that
  highlights every form of *to be* (magenta).

| Language | Weasel words | Passive voice | E-Prime |
| -------- | :----------: | :-----------: | :-----: |
| English  | ✔            | ✔             | ✔       |
| German   | ✔            | ✔             |         |
| French   | basic        |               |         |
| Spanish  | basic        |               |         |
| Dutch    | basic        |               |         |

## Installation

Requires Vim 8.0 or Neovim 0.7 or later.

| Plugin manager | Configuration |
| --- | --- |
| [lazy.nvim](https://github.com/folke/lazy.nvim) | `{ 'mo42/vim-weaselwords' }` |
| [vim-plug](https://github.com/junegunn/vim-plug) | `Plug 'mo42/vim-weaselwords'` |
| [Vundle](https://github.com/VundleVim/Vundle.vim) | `Plugin 'mo42/vim-weaselwords'` |
| [pathogen](https://github.com/tpope/vim-pathogen) | `git clone https://github.com/mo42/vim-weaselwords ~/.vim/bundle/vim-weaselwords` |
| Vim packages | `git clone https://github.com/mo42/vim-weaselwords ~/.vim/pack/plugins/start/vim-weaselwords` |

Run `:helptags ALL` afterwards if your plugin manager does not do it for you,
then see `:help weaselwords`.

## Usage

| Command | Effect |
| --- | --- |
| `:WeaselWords [lang]` | Highlight weasel words and passive voice in the current buffer |
| `:WeaselWordsOff` | Remove the highlighting |
| `:WeaselWordsToggle [lang]` | Toggle the highlighting |
| `:[range]WeaselWordsRemove [lang]` | Delete weasel words from the text (undo with `u`) |
| `:WeaselEPrime [lang]` | Also highlight forms of *to be* |
| `:WeaselEPrimeOff` | Remove only the E-Prime highlighting |

`lang` defaults to `'spelllang'`. Names like `en`, `en_gb` or `de_20` map to
the closest list, and several languages can be combined: `:WeaselWords en,de`.
Highlighting belongs to the buffer and follows it into other windows.

### E-Prime

[E-Prime](https://en.wikipedia.org/wiki/E-Prime) is English without the verb
*to be*: no *is*, *are*, *was*, *been*, *it's*, *I'm*. Avoiding it pushes you
from vague statements of identity ("the meeting was a disaster") to concrete
ones ("the meeting ended without a decision"). Use `:WeaselEPrime` as an
exercise, or set `g:weaselwords_eprime` to include it in `:WeaselWords`.
Contractions with *'s* can also mean *has* ("it's got"), so they are
highlighted either way.

For example, map a key to toggle the highlighting:

```vim
nnoremap <leader>w <Cmd>WeaselWordsToggle<CR>
```

```lua
vim.keymap.set('n', '<leader>w', '<Cmd>WeaselWordsToggle<CR>', { desc = 'Toggle weasel words' })
```

Or switch spell checking and weasel words together, cycling through
languages:

```vim
let s:languages = ['', 'en_us', 'de_de']
function! s:CycleLanguage() abort
  let l:i = (index(s:languages, &l:spell ? &l:spelllang : '') + 1) % len(s:languages)
  if empty(s:languages[l:i])
    setlocal nospell
    WeaselWordsOff
  else
    let &l:spelllang = s:languages[l:i]
    setlocal spell
    WeaselWords
  endif
  echo 'Language: ' . (empty(s:languages[l:i]) ? 'off' : s:languages[l:i])
endfunction
nnoremap <leader>l <Cmd>call <SID>CycleLanguage()<CR>
```

```lua
local languages = { '', 'en_us', 'de_de' }
vim.keymap.set('n', '<leader>l', function()
  local current = vim.wo.spell and vim.bo.spelllang or ''
  local index = vim.fn.index(languages, current) + 1
  local lang = languages[index % #languages + 1]
  if lang == '' then
    vim.wo.spell = false
    vim.cmd('WeaselWordsOff')
  else
    vim.bo.spelllang = lang
    vim.wo.spell = true
    vim.cmd('WeaselWords')
  end
  print('Language: ' .. (lang == '' and 'off' or lang))
end, { desc = 'Cycle spell language' })
```

## Configuration

```vim
" Switch on automatically for these filetypes (default: none).
let g:weaselwords_filetypes = ['markdown', 'text', 'tex', 'mail', 'gitcommit']

" Weasel words only, no passive voice (default: 1).
let g:weaselwords_passive = 0

" Make :WeaselWords highlight E-Prime violations as well (default: 0).
let g:weaselwords_eprime = 1

" Colors. Define them in a ColorScheme autocommand so a colorscheme does not
" clear them.
autocmd ColorScheme * highlight WeaselWord gui=undercurl guisp=Red cterm=underline
                  \ | highlight WeaselPassive gui=undercurl guisp=Blue cterm=underline
                  \ | highlight WeaselEPrime gui=undercurl guisp=Purple cterm=underline
```

### Your own word lists

Lists are looked up in every `weaselwords/` directory on `'runtimepath'`, and
all lists for a language are merged. To add or remove words without editing
the plugin, create `~/.vim/weaselwords/en_us.txt` (Neovim:
`~/.config/nvim/weaselwords/en_us.txt`):

```text
# Comments start with '#'.
leverage
!very
```

`leverage` is now highlighted. `!very` switches off the bundled entry `very`. A
file for a new language, such as `weaselwords/it_it.txt`, adds that language.

## Word list format

`weaselwords/<lang>.txt` has one entry per line:

- Entries ignore case and match at the start of a word, so `detail` also
  matches *detailed*, but `tiny` does not match *destiny*.
- A **trailing space** makes an entry match whole words only: `even `
  matches *even* but not *evening*.
- Entries are literal text, not patterns. Spaces in phrases also match line
  breaks, and `'` also matches `’`.

`weaselwords/passive/<lang>.txt` holds [very magic](https://vimhelp.org/pattern.txt.html#%2F%5Cv)
Vim patterns: auxiliary verbs, a line `--`, then participles. A passive
construction is an auxiliary followed by a participle.

`weaselwords/eprime/<lang>.txt` lists the forms of *to be*, in the same
format as the weasel word lists, except that all entries match whole words
only.

## Contributing

Additions to the word lists and lists for new languages are welcome. Please
run `scripts/normalize_wordlists.sh` (or install the [pre-commit](https://pre-commit.com)
hook with `pre-commit install`) to keep the lists sorted, and `test/run.sh vim`
or `test/run.sh nvim` to run the tests.

Please follow the [code of conduct](CODE_OF_CONDUCT.md).

## License

MIT, see [LICENSE](LICENSE).
