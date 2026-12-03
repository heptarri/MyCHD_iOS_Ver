
        (() => {
          const tables = [];
          function read(doc) {
            for (const table of doc.querySelectorAll('table')) {
              // Expand rowspan/colspan so values remain aligned with headers.
              const grid = [];
              const rows = [...table.rows];
              rows.forEach((row, r) => {
                grid[r] ||= [];
                let col = 0;
                for (const cell of row.cells) {
                  while (grid[r][col] !== undefined) col++;
                  const text = cell.innerText.trim().replace(/\s+/g, ' ');
                  for (let dr=0; dr<Math.min(cell.rowSpan||1,100); dr++) {
                    grid[r+dr] ||= [];
                    for (let dc=0; dc<Math.min(cell.colSpan||1,50); dc++) grid[r+dr][col+dc] = text;
                  }
                  col += Math.min(cell.colSpan||1,50);
                }
              });
              if (grid.length && grid.length < 6000) tables.push(grid.map(row => Array.from(row, v => v || '')));
            }
            for (const frame of doc.querySelectorAll('iframe')) { try { read(frame.contentDocument); } catch {} }
          }
          read(document);
          return JSON.stringify(tables);
        })()
