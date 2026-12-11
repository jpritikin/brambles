import questionnaireJson from "../../schema/questionnaire.json";

export interface Item {
  name: string;
  label: string;
  type: "boolean" | "integer" | "number" | "text" | "choice";
  levels?: string[];
  min?: number;
  max?: number;
  optional?: boolean;
}

export interface Questionnaire {
  perSession?: number;
  items: Item[];
}

export const questionnaires = questionnaireJson.questionnaires as Record<string, Questionnaire>;
