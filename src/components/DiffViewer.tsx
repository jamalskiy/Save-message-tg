import React from 'react';
import { diffWords } from 'diff';
import { cn } from '../lib/utils';

interface DiffViewerProps {
  oldText: string;
  newText?: string;
  className?: string;
}

export function DiffViewer({ oldText, newText, className }: DiffViewerProps) {
  if (!newText) {
    // Handling deleted message
    return (
      <div className={cn("text-red-500 bg-red-50/50 p-2 rounded-md line-through", className)}>
        {oldText}
      </div>
    );
  }

  const differences = diffWords(oldText, newText);

  return (
    <div className={cn("text-gray-800 leading-relaxed whitespace-pre-wrap", className)}>
      {differences.map((part, index) => {
        if (part.added) {
          return (
            <span key={index} className="bg-green-200 text-green-900 rounded-sm px-0.5">
              {part.value}
            </span>
          );
        }
        if (part.removed) {
          return (
            <span key={index} className="bg-red-200 text-red-900 line-through rounded-sm px-0.5">
              {part.value}
            </span>
          );
        }
        return <span key={index}>{part.value}</span>;
      })}
    </div>
  );
}
