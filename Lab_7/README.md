# Лабораторная работа №7. Управление процессами

Монгуш Темир Мергенович · ИУ5-35Б · вариант 11.

[Отчёт](Lab_7.ipynb) · [Colab](https://colab.research.google.com/github/tem1rka/System_programming/blob/main/Lab_7/Lab_7.ipynb) · [Условие](https://github.com/junaart/System_programming/blob/master/Lab_7/Lab_7.ipynb)

В новом Linux-терминале VS Code:

```bash
lab7
bash build.sh
run workers
run launcher
```

Внутри `launcher` команды вводятся без `run`:

```text
task9 examples/input.txt numbers7.txt
spiral
quit
```

`task8 первый_файл второй_файл новый_выходной_файл` запускает другую задачу ЛР5. Имена без пробелов, аргументы разделяются пробелами/табуляцией. Выходные файлы ЛР5 должны быть новыми. Клавиши `l` и `j` в спирали меняют скорость и возвращают к `lab7>` соответственно; `quit` завершает launcher после сбора всех дочерних процессов.

Файловые программы запускаются через fork/execve в фоне: родитель принимает следующие команды и собирает завершившихся детей через wait4. Для интерактивной спирали родитель ждёт её завершения, чтобы не перехватывать клавиатуру ncurses. Окружение, включая TERM, передаётся дочерней программе.

`workers.asm`: 716 случайных целых от 0 до 9999, getrandom, массив в куче через системный вызов brk. Четыре потока созданы raw clone и используют общий массив и отдельные стеки в куче. Они считают кратные 5, простые, наиболее частую цифру и округлённую медиану. Сортируется отдельная копия массива, поэтому гонки записи с другими вычислениями нет.

У нуля учитывается одна цифра 0. При одинаковой частоте выбирается меньшая цифра. Медиана чётного массива — среднее двух центральных элементов; половины округляются вверх. Результаты выводятся самими потоками в произвольном порядке. Родитель ждёт обнуления TID через CLONE_CHILD_CLEARTID/futex, затем освобождает кучу и выводит `all_threads_finished`.

Для проверки можно сохранить исходный массив: `run workers array.bin` (имя нового файла). Тот же массив независимо обрабатывается Python в `check_lab7.py`. Проверки включают 12 случайных и 5 специальных массивов, реальные программы ЛР5 и интерактивную ЛР6 в псевдотерминале. Кадры в ноутбуке получены из фактического вывода.

Чистая Linux-среда: `sudo apt-get install fasm binutils gcc libncurses-dev python3-pyte python3-pil fonts-dejavu-core`, затем `bash build.sh` и `python3 check_lab7.py`.

Материалы: [лекция 10 — fork/execve](https://github.com/junaart/System_programming/blob/master/Lection_10/Lection_10.ipynb), [лекция 12 — clone](https://github.com/junaart/System_programming/blob/master/Lection_12/Lection_12.ipynb), [clone](https://man7.org/linux/man-pages/man2/clone.2.html), [brk](https://man7.org/linux/man-pages/man2/brk.2.html), [futex](https://man7.org/linux/man-pages/man2/futex.2.html).
