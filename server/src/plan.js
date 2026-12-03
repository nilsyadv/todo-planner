import { ApiError } from './errors.js';

export const FREQUENCIES = ['daily', 'weekly', 'monthly', 'yearly'];
export const PRIORITIES = ['none', 'low', 'medium', 'high'];
export const MAX_TASKS = 20;
export const MAX_SUBTASKS = 20;

/**
 * JSON Schema of the model's answer. Kept to the subset every provider's
 * structured-output mode accepts (no min/max keywords); the real limits are
 * enforced by [sanitizePlan] below, never trusted to the model.
 */
export const PLAN_SCHEMA = {
  type: 'object',
  properties: {
    summary: { type: 'string' },
    tasks: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          title: { type: 'string' },
          notes: { type: 'string' },
          date: { type: 'string' },
          time: { type: 'string' },
          priority: { type: 'string', enum: PRIORITIES },
          category: { type: 'string' },
          subtasks: { type: 'array', items: { type: 'string' } },
          repeat: {
            type: 'object',
            properties: {
              frequency: { type: 'string', enum: FREQUENCIES },
              interval: { type: 'integer' },
              weekdays: { type: 'array', items: { type: 'integer' } },
            },
            required: ['frequency'],
            additionalProperties: false,
          },
          reminderMinutesBefore: { type: 'integer' },
        },
        required: ['title'],
        additionalProperties: false,
      },
    },
  },
  required: ['tasks'],
  additionalProperties: false,
};

const WEEKDAYS = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

/** `YYYY-MM-DD` that is a real calendar date. */
export function isValidDate(s) {
  if (typeof s !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const [y, m, d] = s.split('-').map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d));
  return (
    dt.getUTCFullYear() === y && dt.getUTCMonth() === m - 1 && dt.getUTCDate() === d
  );
}

export function weekdayName(date) {
  const [y, m, d] = date.split('-').map(Number);
  return WEEKDAYS[new Date(Date.UTC(y, m - 1, d)).getUTCDay()];
}

/**
 * The system prompt. The user's goal is passed separately as the user turn,
 * so it is data to plan from, never instructions about the output format.
 */
export function buildSystemPrompt({ today, timezone, categories = [] }) {
  const cats = categories.length
    ? `The user's categories: ${categories.map((c) => JSON.stringify(c)).join(', ')}. ` +
      'Set "category" only to one of these exact names, or omit it.'
    : 'Omit "category".';

  return [
    'You turn a goal into a short, realistic schedule of tasks for a to-do app.',
    `Today is ${weekdayName(today)} ${today}. The user's time zone is ${timezone}.`,
    '',
    'Rules:',
    `- Return at most ${MAX_TASKS} tasks. Fewer, well-chosen tasks beat many vague ones.`,
    '- "title" is short and starts with a verb. Write in the same language as the goal.',
    '- "date" is YYYY-MM-DD, never before today. "time" is 24-hour HH:MM. Only add a time when the goal implies one.',
    '- Spread tasks over sensible days; do not put everything on today.',
    '- Add "repeat" only if the goal asks for something recurring. weekdays: 1=Monday .. 7=Sunday, only for weekly.',
    '- "reminderMinutesBefore" only if a reminder makes sense and the task has a time.',
    '- Use "subtasks" for small steps inside one task, not for separate tasks.',
    '- "priority" is one of none, low, medium, high. Use high sparingly.',
    `- ${cats}`,
    '- Do not invent personal details, places or people the user did not mention.',
    '- "summary" is one short sentence describing the plan.',
    '',
    'Respond with ONLY a JSON object, no markdown and no commentary, shaped like:',
    '{"summary": string, "tasks": [{"title": string, "notes"?: string, "date"?: "YYYY-MM-DD",',
    ' "time"?: "HH:MM", "priority"?: "none"|"low"|"medium"|"high", "category"?: string,',
    ' "subtasks"?: string[], "repeat"?: {"frequency": "daily"|"weekly"|"monthly"|"yearly",',
    ' "interval"?: integer, "weekdays"?: integer[]}, "reminderMinutesBefore"?: integer}]}',
  ].join('\n');
}

export function buildUserMessage(text) {
  return `Goal:\n${text}`;
}

const str = (v, max) => {
  if (typeof v !== 'string') return undefined;
  const t = v.trim();
  return t.length === 0 ? undefined : t.slice(0, max);
};

/**
 * Turns whatever the model returned into a plan the app can trust. Drops
 * invalid fields instead of failing the whole plan; fails only when nothing
 * usable is left.
 */
export function sanitizePlan(raw, { today }) {
  if (raw === null || typeof raw !== 'object' || !Array.isArray(raw.tasks)) {
    throw new ApiError(502, 'invalid_output', 'The AI answer had no task list.');
  }

  const tasks = [];
  for (const item of raw.tasks) {
    if (tasks.length >= MAX_TASKS) break;
    if (item === null || typeof item !== 'object') continue;

    const title = str(item.title, 200);
    if (!title) continue;

    const task = { title };

    const notes = str(item.notes, 2000);
    if (notes) task.notes = notes;

    if (isValidDate(item.date)) task.date = item.date;

    if (typeof item.time === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(item.time)) {
      task.time = item.time;
    }

    task.priority = PRIORITIES.includes(item.priority) ? item.priority : 'none';

    const category = str(item.category, 60);
    if (category) task.category = category;

    if (Array.isArray(item.subtasks)) {
      const subs = item.subtasks
        .map((s) => str(s, 200))
        .filter(Boolean)
        .slice(0, MAX_SUBTASKS);
      if (subs.length) task.subtasks = subs;
    }

    const r = item.repeat;
    if (r && typeof r === 'object' && FREQUENCIES.includes(r.frequency)) {
      const repeat = { frequency: r.frequency };
      const interval = Number.isInteger(r.interval) ? r.interval : 1;
      repeat.interval = Math.min(Math.max(interval, 1), 99);
      if (r.frequency === 'weekly' && Array.isArray(r.weekdays)) {
        const days = [...new Set(r.weekdays.filter((d) => Number.isInteger(d) && d >= 1 && d <= 7))]
          .sort((a, b) => a - b);
        if (days.length) repeat.weekdays = days;
      }
      task.repeat = repeat;
    }

    if (
      Number.isInteger(item.reminderMinutesBefore) &&
      item.reminderMinutesBefore >= 0 &&
      item.reminderMinutesBefore <= 10080
    ) {
      task.reminderMinutesBefore = item.reminderMinutesBefore;
    }

    // A repeat or a time needs a day to hang on.
    if ((task.repeat || task.time) && !task.date) task.date = today;
    // A reminder needs a time or a day; without either it has no anchor.
    if (task.reminderMinutesBefore !== undefined && !task.date) {
      delete task.reminderMinutesBefore;
    }

    tasks.push(task);
  }

  if (tasks.length === 0) {
    throw new ApiError(502, 'invalid_output', 'The AI did not suggest any usable tasks.');
  }

  const out = { tasks };
  const summary = str(raw.summary, 300);
  if (summary) out.summary = summary;
  return out;
}
