extends Node
## Autoload: runs work off the main thread (rendering the music loops) and
## collects every task it starts.
##
## WorkerThreadPool keeps a task, and the lambda it runs, until someone waits
## for it. A task nobody waits for is only freed when the engine shuts down,
## after the scripts are gone, and freeing its lambda then crashes the game on
## exit ("orphaned lambdas becoming invalid at destruction of script"). So every
## background task goes through run(): finished tasks are collected each frame,
## and the game waits for unfinished ones before it closes.

var _tasks: Array[int] = []


func _ready() -> void:
	set_process(false)


## Runs `work` on a worker thread. `work` must not touch the scene tree; hand
## results back with call_deferred.
func run(work: Callable) -> void:
	if Settings.restarting:
		return
	_tasks.append(WorkerThreadPool.add_task(work))
	set_process(true)


func _process(_delta: float) -> void:
	for id: int in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_tasks.erase(id)
	set_process(not _tasks.is_empty())


func _exit_tree() -> void:
	for id: int in _tasks:
		# A task building scenery asks the RenderingServer things that only the
		# main thread answers, once per frame. Blocking here would leave it
		# waiting forever (the game hangs when it closes), so keep answering
		# until the task is done.
		while not WorkerThreadPool.is_task_completed(id):
			RenderingServer.force_sync()
			OS.delay_msec(2)
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()
