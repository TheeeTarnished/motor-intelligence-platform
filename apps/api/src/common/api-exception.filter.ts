import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { Request, Response } from 'express';

@Catch()
export class ApiExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger('ApiException');

  catch(exception: unknown, host: ArgumentsHost): void {
    const context = host.switchToHttp();
    const response = context.getResponse<Response>();
    const request = context.getRequest<Request>();
    const status =
      exception instanceof HttpException
        ? exception.getStatus()
        : HttpStatus.INTERNAL_SERVER_ERROR;
    const raw =
      exception instanceof HttpException
        ? exception.getResponse()
        : { message: 'Internal server error' };
    const message =
      typeof raw === 'string'
        ? raw
        : Array.isArray((raw as any)?.message)
          ? (raw as any).message.join(', ')
          : (raw as any)?.message || 'Internal server error';
    const code = (raw as any)?.code;

    // Unexpected errors must leave a trace: without this, a 500 response gives
    // no clue about the underlying failure.
    if (!(exception instanceof HttpException)) {
      this.logger.error(
        `Unhandled exception on ${request.method} ${request.url}`,
        exception instanceof Error ? exception.stack : String(exception),
      );
    }

    response.status(status).json({
      success: false,
      error: {
        code: code || (exception instanceof HttpException ? 'REQUEST_ERROR' : 'INTERNAL_ERROR'),
        message,
      },
      path: request.url,
      timestamp: new Date().toISOString(),
    });
  }
}
