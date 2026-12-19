" Minimal test runner: sources test/test_*.vim, calls every Test_* function
" and reports failures collected in v:errors. Exits non-zero on failure.
" Run through test/run.sh.

set nocompatible
let s:root = fnamemodify(expand('<sfile>:p'), ':h:h')
let &runtimepath = s:root . ',' . &runtimepath
execute 'runtime plugin/weaselwords.vim'

function! s:Out(line) abort
  call writefile([a:line], '/dev/stdout', 'a')
endfunction

for s:file in glob(s:root . '/test/test_*.vim', 0, 1)
  execute 'source' fnameescape(s:file)
endfor

let s:tests = map(split(execute('function /^Test_'), "\n"),
      \ 'matchstr(v:val, ''^function \zsTest_\w\+'')')
call filter(s:tests, '!empty(v:val)')

let s:failed = 0
for s:test in sort(s:tests)
  let v:errors = []
  silent! %bwipeout!
  silent! only!
  try
    call call(s:test, [])
  catch
    call add(v:errors, 'Exception: ' . v:exception . ' @ ' . v:throwpoint)
  endtry
  if empty(v:errors)
    call s:Out('ok   ' . s:test)
  else
    let s:failed += 1
    call s:Out('FAIL ' . s:test)
    for s:err in v:errors
      call s:Out('     ' . s:err)
    endfor
  endif
endfor

call s:Out(printf('%d tests, %d failed', len(s:tests), s:failed))
if s:failed
  cquit!
endif
qall!
