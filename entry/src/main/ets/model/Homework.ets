export interface Step {
  id: number;
  text: string;
  done: boolean;
}

export interface Homework {
  id: number;
  title: string;
  course: string;
  note: string;
  dueAt: number;
  priority: number;
  completedAt: number;
  steps: Step[];
  photo: string;
}

export interface HomeworkTemplate {
  id: string;
  title: string;
  description: string;
  steps: string[];
}

export interface TemplateCatalog {
  version: number;
  templates: HomeworkTemplate[];
}

export interface HomeworkGroup {
  label: string;
  tasks: Homework[];
}

export function newHomework(): Homework {
  return { id: 0, title: '', course: '', note: '', dueAt: 0, priority: 0, completedAt: 0, steps: [], photo: '' };
}

export function doneCount(task: Homework): number {
  return task.steps.filter((step: Step) => step.done).length;
}

export function groupHomework(tasks: Homework[], now: number, archived: boolean, course: string): HomeworkGroup[] {
  const endOfToday = new Date(now);
  endOfToday.setHours(24, 0, 0, 0);
  const groups: HomeworkGroup[] = archived
    ? [{ label: '已完成', tasks: [] }]
    : [
      { label: '已逾期', tasks: [] }, { label: '今天到期', tasks: [] },
      { label: '即将到期', tasks: [] }, { label: '无截止日期', tasks: [] }
    ];
  const filtered = tasks.filter((task: Homework) =>
    (task.completedAt > 0) === archived && (!course || task.course === course));
  filtered.sort((a: Homework, b: Homework) => archived
    ? b.completedAt - a.completedAt || b.id - a.id
    : (a.dueAt || Number.MAX_SAFE_INTEGER) - (b.dueAt || Number.MAX_SAFE_INTEGER) ||
      b.priority - a.priority || b.id - a.id);
  filtered.forEach((task: Homework) => {
    const index = archived ? 0 : !task.dueAt ? 3 : task.dueAt < now ? 0 : task.dueAt < endOfToday.getTime() ? 1 : 2;
    groups[index].tasks.push(task);
  });
  return groups.filter((group: HomeworkGroup) => group.tasks.length > 0);
}

export function formatDue(value: number): string {
  if (!value) {
    return '无截止日期';
  }
  const date = new Date(value);
  const hours = date.getHours().toString().padStart(2, '0');
  const minutes = date.getMinutes().toString().padStart(2, '0');
  return date.getFullYear() + '年' + (date.getMonth() + 1) + '月' + date.getDate() + '日 ' + hours + ':' + minutes;
}
