# Claude 接手 Zero5

先读 [AGENTS.md](AGENTS.md)、[当前交接](HANDOFF.md)、[任务总表](TASKS.md) 和 [领取流程](AGENT_QUEUE.md)。从干净克隆核对远端 main。一次只做一个任务，使用公开代号 Claude 和项目提交身份。

- 已有领取凭据时直接按凭据核验。没有凭据时先运行 `python3 tools/agent_task.py list`。若用户指定任务，先读对应任务书中的领取条件。一般的「继续开发」按队列自动领取一项。
- 仅在核验出 **VERIFIED** 后动手。按编号查找 `tasks/<编号>.md`，有任务书就连同 [ROADMAP.md](ROADMAP.md) 执行。首份任务书为 [AI01 工厂守卫开火](tasks/AI01.md)。是否可领取以远端队列为准。
- 跑验收，按 AGENTS.md 维护三份交接记录，检查额度。只有领取工具可为登记任务写入 main。把改动交到独立工作分支或按代领指令导出补丁，交由 Codex 审核合并。
